import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_sdk/miau_sdk.dart';
import 'package:miau_sdk/src/miau_update_transport_policy.dart';

final _uri = Uri.https('miau-versao.vercel.app', '/version.json');

const _metadata = {
  'schema': 1,
  'app': 'miau',
  'tag': 'miau-v2.0.0',
  'versionCode': 110,
};

MiauUpdateClient _client({
  Map<String, Object> metadata = _metadata,
  Future<MiauUpdateResponse> Function(Uri)? fetch,
  Future<bool> Function(Uri)? launch,
  MiauAndroidUpdate? androidUpdate,
  bool supported = true,
  int code = 100,
}) => MiauUpdateClient(
  config: MiauUpdateConfig(
    packageName: 'app.miau.test',
    owner: 'miau-apps',
    repository: 'miau',
    apkAsset: 'miau.apk',
    publicVersionUri: _uri,
    versionTagPrefix: 'miau-v',
  ),
  readPackage: () async => MiauInstalledBuild(
    packageName: 'app.miau.test',
    version: '1.0.0',
    versionCode: code,
  ),
  isAndroidRelease: () => supported,
  fetchManifest:
      fetch ??
      (uri) async {
        expect(uri, _uri);
        return MiauUpdateResponse(200, jsonEncode(metadata));
      },
  launch: launch,
  androidUpdate: androidUpdate,
);

void main() {
  test('feed público não autoriza baixar nem escolhe o destino', () async {
    final opened = <Uri>[];
    final client = _client(
      launch: (uri) async {
        opened.add(uri);
        return true;
      },
    );
    final result = await client.check();
    expect(result.status, MiauUpdateStatus.available);
    expect(result.installedVersion, '1.0.0');
    expect(result.latestVersion, '2.0.0');
    expect(opened, isEmpty);
    expect(await client.openApk(result), isTrue);
    expect(
      opened.single.toString(),
      'https://github.com/miau-apps/miau/releases/tag/miau-v2.0.0',
    );
    final stale = await _client(code: 111).check();
    expect(stale.status, MiauUpdateStatus.current);
    expect(stale.latestVersion, '2.0.0');
    expect(await client.openApk(stale), isFalse);
  });

  test('rejeita pacote errado, beta, URL e código inválido no JSON', () async {
    for (final replacement in [
      {'app': 'outro'},
      {'tag': 'miau-v2.0.0-beta.1'},
      {'tag': 'v2.0.0'},
      {'apkUrl': 'https://example.test/app.apk'},
      {'versionCode': '110'},
      {'versionCode': 0},
    ]) {
      final result = await _client(metadata: {..._metadata, ...replacement})
          .check();
      expect(
        result.status,
        MiauUpdateStatus.unavailable,
        reason: '$replacement',
      );
      expect(result.latestVersion, isNull);
      expect(result.installedVersion, '1.0.0');
    }
  });

  test('rejeita URL de metadados não canônica e redirecionamentos', () {
    expect(isCanonicalMiauManifest(_uri), isTrue);
    for (final bad in [
      'http://miau-versao.vercel.app/version.json',
      'https://miau-versao.vercel.app.evil.test/version.json',
      'https://miau-versao.vercel.app/version.json?q=a',
      'https://miau-versao.vercel.app/version.json#x',
      'https://miau-versao.vercel.app/a/version.json',
      'https://a.b.vercel.app/version.json',
      'https://token@miau-versao.vercel.app/version.json',
    ]) {
      expect(isCanonicalMiauManifest(Uri.parse(bad)), isFalse, reason: bad);
    }
    expect(
      permitsMiauManifestRedirect(origin: _uri, current: _uri, target: _uri),
      isFalse,
    );
  });

  test('aviso persiste um por versão só depois de exibir', () async {
    final saved = <String>{};
    MiauUpdateNotice notice() => MiauUpdateNotice(
      client: _client(),
      wasShown: (key) async => saved.contains(key),
      markShown: (key) async {
        saved.add(key);
      },
    );
    final first = notice();
    await first.checkAndNotify((_) async => false);
    expect(saved, isEmpty);
    final gate = Completer<bool>();
    var shown = 0;
    final pending = first.checkAndNotify((release) {
      shown++;
      return gate.future;
    });
    await first.checkAndNotify((_) async {
      fail('não abre um segundo aviso enquanto o primeiro está rodando');
    });
    gate.complete(true);
    await pending;
    expect(shown, 1);
    expect(saved.single, 'miau-update:app.miau.test:official:2.0.0:110');
    await notice().checkAndNotify((_) async {
      fail('não repete o aviso depois de reiniciar');
    });
  });

  testWidgets('Ajustes baixa dentro do app após tocar', (tester) async {
    final finished = Completer<bool>();
    var downloads = 0;
    var navigations = 0;
    final client = _client(
      launch: (_) async {
        navigations++;
        return true;
      },
      androidUpdate:
          ({required release, required installed, required onProgress}) {
            expect(release.versionCode, 110);
            expect(installed.packageName, 'app.miau.test');
            downloads++;
            onProgress(0.5);
            return finished.future;
          },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MiauUpdateSettings(client: client)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Versão instalada: 1.0.0'), findsOneWidget);
    expect(find.text('Versão mais recente: 2.0.0'), findsOneWidget);
    expect(downloads, 0);
    await tester.tap(find.text('Atualizar'));
    await tester.pump();
    expect(find.text('Baixando atualização… 50%'), findsOneWidget);
    expect(downloads, 1);
    expect(navigations, 0);
    finished.complete(true);
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('sem adaptador não oferece abrir GitHub', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MiauUpdateSettings(client: _client())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Download dentro do app indisponível.'), findsOneWidget);
    expect(find.text('Atualizar'), findsNothing);
  });

  testWidgets('offline preserva versão instalada; fora do Android, oculta', (
    tester,
  ) async {
    var requests = 0;
    Future<MiauUpdateResponse> offline(Uri _) async {
      requests++;
      throw StateError('offline');
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MiauUpdateSettings(client: _client(fetch: offline)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Versão instalada: 1.0.0'), findsOneWidget);
    expect(
      find.text('Versão mais recente: Não foi possível consultar'),
      findsOneWidget,
    );
    expect(find.text('Abrir no GitHub'), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MiauUpdateSettings(
            client: _client(fetch: offline, supported: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verificar atualização'), findsNothing);
    expect(requests, 1);
  });
}
