import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:miau_sdk/src/miau_update.dart';

MiauUpdateConfig _config({
  String repo = 'miaugic',
  String? apkAsset,
  bool legacy = false,
  bool beta = false,
}) => MiauUpdateConfig(
  packageName: 'com.clara.test',
  owner: 'claralimasilva',
  repository: repo,
  apkAsset: apkAsset ?? '$repo.apk',
  allowLegacyWithoutVersionCode: legacy,
  betaEnabled: beta,
);

final String _hash = List.filled(64, 'a').join();

Map<String, Object> _modern(String version, int code) => {
  'version': version,
  'versionCode': code,
  'apkUrl':
      'https://github.com/claralimasilva/miaugic/releases/download/v$version/miaugic.apk',
  'signingCertificateSha256': _hash,
};

MiauUpdateResponse _ok(Map<String, Object> manifest) =>
    MiauUpdateResponse(200, jsonEncode(manifest));

MiauUpdateClient _client(
  Future<MiauUpdateResponse> Function(Uri) fetch, {
  MiauUpdateConfig? config,
  String version = '1.0.0',
  int? code = 100,
  Future<bool> Function(Uri)? launch,
  DateTime Function()? now,
  bool Function()? enabled,
  bool Function()? runtime,
  String packageName = 'com.clara.test',
  MiauUpdateManifest Function(String)? parse,
}) => MiauUpdateClient(
  config: config ?? _config(),
  readPackage: () async => MiauInstalledBuild(
    packageName: packageName,
    version: version,
    versionCode: code,
  ),
  isAndroidRelease: runtime ?? () => true,
  isEnabled: enabled,
  fetchManifest: fetch,
  launch: launch,
  now: now,
  parseManifest: parse,
);

void main() {
  test(
    'Miaugic checks exact release feed and opens only on explicit action',
    () async {
      final seen = <Uri>[];
      final opened = <Uri>[];
      final client = _client(
        (uri) async {
          seen.add(uri);
          return _ok(_modern('1.0.1', 101));
        },
        launch: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      expect(seen, isEmpty);
      final result = await client.check();
      expect(result.status, MiauUpdateStatus.available);
      expect(
        seen.single.toString(),
        'https://github.com/claralimasilva/miaugic/releases/latest/download/version.json',
      );
      expect(result.release!.versionCode, 101);
      expect(result.release!.signingCertificateSha256, _hash);
      expect(opened, isEmpty);
      final unrelated = await _client((_) async => _ok(_modern('1.0.2', 102)))
          .check();
      expect(await client.openApk(unrelated), isFalse);
      expect(await client.openApk(result), isTrue);
      expect(opened.single.toString(), _modern('1.0.1', 101)['apkUrl']);
    },
  );

  test(
    'no package lookup or network on unsupported runtime and opt-out',
    () async {
      for (final options in [(false, true), (true, false)]) {
        final client = MiauUpdateClient(
          config: _config(),
          readPackage: () async => throw StateError('package read'),
          fetchManifest: (_) async => throw StateError('network'),
          isAndroidRelease: () => options.$1,
          isEnabled: () => options.$2,
        );
        expect(
          (await client.check(manual: true)).status,
          MiauUpdateStatus.unsupported,
        );
      }
    },
  );

  test('does not fetch on different installed package', () async {
    var reads = 0;
    final client = _client((_) async {
      reads++;
      return _ok(_modern('1.0.1', 101));
    }, packageName: 'com.clara.other');
    expect((await client.check()).status, MiauUpdateStatus.unsupported);
    expect(reads, 0);
  });

  test(
    'rejects altered URL, assets, tags, schema, checksums and release code',
    () async {
      final exact = _modern('1.2.0', 120);
      final trusted = exact['apkUrl'] as String;
      for (final replacement in [
        {'apkUrl': trusted.replaceFirst('https', 'http')},
        {'apkUrl': trusted.replaceFirst('github.com', 'github.com.evil.test')},
        {'apkUrl': trusted.replaceFirst('/claralimasilva/', '/wrong/')},
        {'apkUrl': trusted.replaceFirst('/v1.2.0/', '/v1.2.1/')},
        {'apkUrl': trusted.replaceFirst('miaugic.apk', 'miaugic-test.apk')},
        {'apkUrl': '$trusted?download=true'},
        {'apkUrl': '$trusted#fragment'},
        {'apkUrl': trusted.replaceFirst('github.com', 'github.com:443')},
        {'apkUrl': trusted.replaceFirst('github.com', 'user@github.com')},
        {'app': 'wrong'},
        {'tag': 'v8.9.0'},
        {'schema': 4},
        {'schema': 1},
        {'checksumUrl': '$trusted.sha256?wrong'},
        {'sha256': 'not-a-checksum'},
        {'versionCode': 0},
        {'versionCode': 2100000001},
      ]) {
        final client = _client((_) async => _ok({...exact, ...replacement}));
        expect(
          (await client.check()).status,
          MiauUpdateStatus.unavailable,
          reason: '$replacement',
        );
      }
      final injected = _client(
        (_) async => const MiauUpdateResponse(200, 'format ignored'),
        parse: (_) => const MiauUpdateManifest(
          version: '1.0.1',
          apkUrl: 'https://elsewhere.test/miaugic.apk',
          versionCode: 101,
        ),
      );
      expect((await injected.check()).status, MiauUpdateStatus.unavailable);
    },
  );

  test('Treino, Crochê and Remédios schema-1 fixtures retain asset rules', () async {
    for (final (app, asset, code) in [
      ('miau-treino', 'miau-treino.apk', null),
      ('miau-croche', 'miau-croche.apk', 0),
      ('miau-croche', 'miau-croche.apk', 101),
      ('miau-remedios', 'miau-remedios-{version}.apk', null),
    ]) {
      final apk =
          'https://github.com/claralimasilva/$app/releases/download/v1.0.1/${asset.replaceAll('{version}', '1.0.1')}';
      final payload = <String, Object>{
        'schema': 1,
        'app': app,
        'tag': 'v1.0.1',
        'apkUrl': apk,
        'checksumUrl': '$apk.sha256',
        'notes': 'Atualização Miau.',
        if (code != null) 'versionCode': code,
        if (app != 'miau-treino') 'sha256': _hash,
      };
      final legacy = code == null || code == 0;
      final client = _client(
        (_) async => _ok(payload),
        config: _config(repo: app, apkAsset: asset, legacy: legacy),
      );
      final result = await client.check();
      expect(result.status, MiauUpdateStatus.available, reason: app);
      expect(result.release!.versionCode, legacy ? isNull : code);
      if (legacy) {
        final notOptedIn = _client(
          (_) async => _ok(payload),
          config: _config(repo: app, apkAsset: asset),
        );
        expect((await notOptedIn.check()).status, MiauUpdateStatus.unavailable);
      }
    }
  });

  test(
    'beta is explicit, uses its own cache and never contaminates official',
    () async {
      final feeds = <Uri>[];
      final client = _client(
        (uri) async {
          feeds.add(uri);
          return _ok(
            _modern(uri.host == 'github.com' ? '1.1.0' : '1.2.0-beta.10', 102),
          );
        },
        config: _config(beta: true),
        version: '1.1.0-beta.2',
      );
      final beta = await client.check(channel: MiauUpdateChannel.beta);
      final official = await client.check();
      expect(beta.release!.version, '1.2.0-beta.10');
      expect(official.release!.version, '1.1.0');
      expect(
        feeds.first.toString(),
        'https://claralimasilva.github.io/miaugic/version-beta.json',
      );
      expect(
        identical(await client.check(channel: MiauUpdateChannel.beta), beta),
        isTrue,
      );
      expect(feeds.length, 2);
      final prerelease = _client(
        (_) async => _ok(_modern('1.1.0-beta.1', 110)),
      );
      expect((await prerelease.check()).status, MiauUpdateStatus.unavailable);
      expect(
        (await prerelease.check(channel: MiauUpdateChannel.beta)).status,
        MiauUpdateStatus.unsupported,
      );
      final blockedDowngrade = _client(
        (_) async => _ok(_modern('1.1.0-beta.2', 110)),
        config: _config(beta: true),
        version: '1.1.0-beta.10',
      );
      expect(
        (await blockedDowngrade.check(channel: MiauUpdateChannel.beta)).status,
        MiauUpdateStatus.current,
      );
    },
  );

  test(
    'checks both version and code and fails closed without known code',
    () async {
      final cases = [
        ('0.9.9', 110, 100, MiauUpdateStatus.current),
        ('1.0.0', 101, 100, MiauUpdateStatus.available),
        ('1.0.1', 100, 100, MiauUpdateStatus.current),
        ('1.0.1', 101, null, MiauUpdateStatus.unavailable),
      ];
      for (final (version, remote, local, status) in cases) {
        expect(
          (await _client(
            (_) async => _ok(_modern(version, remote)),
            code: local,
          ).check()).status,
          status,
        );
      }
    },
  );

  test(
    'coalesces checks, caches success, and honors rate limit on manual',
    () async {
      var now = DateTime.utc(2026);
      var reads = 0;
      final pending = Completer<MiauUpdateResponse>();
      final client = _client((_) async {
        reads++;
        if (reads == 1) return pending.future;
        return const MiauUpdateResponse(
          429,
          '',
          retryAfter: Duration(minutes: 5),
        );
      }, now: () => now);
      final first = client.check();
      final duplicate = client.check(manual: true);
      pending.complete(_ok(_modern('1.0.1', 110)));
      expect(identical(await first, await duplicate), isTrue);
      expect(reads, 1);
      await client.check();
      expect(reads, 1);
      expect(
        (await client.check(manual: true)).status,
        MiauUpdateStatus.unavailable,
      );
      now = now.add(const Duration(minutes: 4));
      await client.check(manual: true);
      expect(reads, 2);
      now = now.add(const Duration(minutes: 1));
      await client.check(manual: true);
      expect(reads, 3);
    },
  );

  test(
    'oversized or invalid manifests and gateway unavailability fail closed',
    () async {
      for (final raw in [
        '{ invalid',
        '{"schema":1,"app":"miaugic","available":false}',
        List.filled(MiauUpdateClient.maxManifestBytes, '🐱').join(),
      ]) {
        final client = _client((_) async => MiauUpdateResponse(200, raw));
        expect((await client.check()).status, MiauUpdateStatus.unavailable);
      }
    },
  );
}
