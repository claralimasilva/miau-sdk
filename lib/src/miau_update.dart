import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'miau_update_transport_policy.dart';

enum MiauUpdateChannel { official, beta }

enum MiauUpdateFeed { githubRelease, githubPages }

enum MiauUpdateStatus { unsupported, unavailable, current, available }

class MiauUpdateConfig {
  MiauUpdateConfig({
    required this.packageName,
    required this.owner,
    required this.repository,
    required this.apkAsset,
    this.manifestApp,
    this.officialFeed = MiauUpdateFeed.githubRelease,
    this.publicVersionUri,
    this.versionTagPrefix = 'v',
    this.betaEnabled = false,
    this.allowLegacyWithoutVersionCode = false,
  }) {
    if ((publicVersionUri != null &&
            (!isMiauVersionOnlyFeed(publicVersionUri!) ||
                officialFeed != MiauUpdateFeed.githubRelease ||
                allowLegacyWithoutVersionCode)) ||
        (publicVersionUri == null && versionTagPrefix != 'v') ||
        !RegExp(r'^[a-zA-Z][a-zA-Z0-9-]{0,63}$').hasMatch(versionTagPrefix) ||
        !RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$')
            .hasMatch(packageName) ||
        !RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9-]*$').hasMatch(owner) ||
        !RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*$').hasMatch(repository) ||
        (manifestApp != null &&
            !RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*$').hasMatch(manifestApp!)) ||
        !RegExp(
          r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*(?:\{version\}[a-zA-Z0-9_.-]*)?\.apk$',
        ).hasMatch(apkAsset)) {
      throw ArgumentError('Configuração inválida de atualização Miau.');
    }
  }

  final String packageName, owner, repository;

  /// Literal APK name, or one `{version}` placeholder for a versioned name.
  final String apkAsset;

  /// Value expected in the optional `app` manifest field; defaults to repo.
  final String? manifestApp;
  final MiauUpdateFeed officialFeed;

  /// Optional public Vercel metadata for a repository whose APK needs login.
  /// The metadata does not determine any download origin or include an APK URL.
  final Uri? publicVersionUri;
  final String versionTagPrefix;
  final bool betaEnabled;

  /// Must be explicitly enabled for old manifests with no Android build code.
  final bool allowLegacyWithoutVersionCode;

  Uri? manifestUri(MiauUpdateChannel channel) {
    if (channel == MiauUpdateChannel.beta) {
      if (!betaEnabled) return null;
      return Uri.https('$owner.github.io', '/$repository/version-beta.json');
    }
    if (publicVersionUri case final uri?) return uri;
    return switch (officialFeed) {
      MiauUpdateFeed.githubRelease => Uri.https(
        'github.com',
        '/$owner/$repository/releases/latest/download/version.json',
      ),
      MiauUpdateFeed.githubPages => Uri.https(
        '$owner.github.io',
        '/$repository/version.json',
      ),
    };
  }

  String _tag(String version, MiauUpdateChannel channel) =>
      '${channel == MiauUpdateChannel.official ? versionTagPrefix : 'v'}$version';

  Uri _expectedApk(String version, MiauUpdateChannel channel) => Uri.https(
    'github.com',
    '/$owner/$repository/releases/download/${_tag(version, channel)}/'
        '${apkAsset.replaceAll('{version}', version)}',
  );
}

class MiauInstalledBuild {
  const MiauInstalledBuild({
    required this.packageName,
    required this.version,
    required this.versionCode,
  });

  final String packageName, version;
  final int? versionCode;
}

/// Data from an untrusted manifest. The client validates these fields even
/// when apps provide a custom parser.
class MiauUpdateManifest {
  const MiauUpdateManifest({
    required this.version,
    required this.apkUrl,
    this.versionCode,
    this.schema,
    this.tag,
    this.app,
    this.notes,
    this.checksumUrl,
    this.sha256,
    this.signingCertificateSha256,
  });

  final String version, apkUrl;
  final int? versionCode, schema;
  final String? tag, app, notes, checksumUrl, sha256, signingCertificateSha256;

  /// Supports Miaugic's modern fields and existing Miau schema-1 manifests.
  /// Throws on a malformed or explicitly unavailable response.
  factory MiauUpdateManifest.parse(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> || decoded['available'] == false) {
      throw const FormatException('Manifesto indisponível.');
    }
    String? string(String key) {
      final value = decoded[key];
      if (value is! String && decoded.containsKey(key)) {
        throw FormatException('Campo inválido: $key.');
      }
      return value as String?;
    }

    int? integer(String key) {
      final value = decoded[key];
      if (value is! int && decoded.containsKey(key)) {
        throw FormatException('Campo inválido: $key.');
      }
      return value as int?;
    }

    final schema = integer('schema');
    final tag = string('tag');
    final version =
        string('version') ??
        (schema == 1 && tag != null && tag.startsWith('v')
            ? tag.substring(1)
            : null);
    final url = string('apkUrl');
    if (version == null || url == null) {
      throw const FormatException('Versão ou APK ausente.');
    }
    final code = integer('versionCode');
    if (schema != 1 && code == null) {
      throw const FormatException('Código Android ausente.');
    }
    return MiauUpdateManifest(
      version: version,
      apkUrl: url,
      schema: schema,
      tag: tag,
      versionCode: code,
      app: string('app'),
      notes: string('notes'),
      checksumUrl: string('checksumUrl'),
      sha256: string('sha256'),
      signingCertificateSha256: string('signingCertificateSha256'),
    );
  }
}

class MiauUpdateResponse {
  const MiauUpdateResponse(this.statusCode, this.body, {this.retryAfter});

  final int statusCode;
  final String body;

  /// Value parsed from Retry-After for HTTP 429/503, if present.
  final Duration? retryAfter;
}

typedef MiauUpdateFetch = Future<MiauUpdateResponse> Function(Uri uri);
typedef MiauReadInstalledBuild = Future<MiauInstalledBuild> Function();

class MiauUpdateRelease {
  const MiauUpdateRelease._({
    required this.channel,
    required this.version,
    required this.apkUri,
    this.versionCode,
    this.notes,
    this.sha256,
    this.signingCertificateSha256,
  });

  final MiauUpdateChannel channel;
  final String version;
  final int? versionCode;
  final Uri apkUri;
  final String? notes, sha256, signingCertificateSha256;
}

class MiauUpdateResult {
  const MiauUpdateResult._(
    this.status, {
    this.release,
    this.installedVersion,
    this.latestVersion,
  });

  final MiauUpdateStatus status;
  final MiauUpdateRelease? release;

  /// Null only when a version could not be read or validated.
  final String? installedVersion, latestVersion;
}

class _ChannelState {
  Future<MiauUpdateResult>? inFlight;
  MiauUpdateResult? result;
  DateTime? checkedAt;
  DateTime? blockedUntil;
}

/// Trusted host adapter: downloads to private storage, verifies the APK and
/// opens only the Android installer. Return true if Android accepted the intent.
typedef MiauAndroidUpdate = Future<bool> Function({
  required MiauUpdateRelease release,
  required MiauInstalledBuild installed,
  required void Function(double?) onProgress,
});

/// Optional client for Android sideloaded builds. Nothing runs at import or
/// construction; apps opt into checks and a visible user-triggered open action.
/// Injected transport must be public, bounded and enforce safe redirects.
class MiauUpdateClient {
  MiauUpdateClient({
    required this.config,
    required MiauReadInstalledBuild readPackage,
    required MiauUpdateFetch fetchManifest,
    Future<bool> Function(Uri)? launch,
    MiauAndroidUpdate? androidUpdate,
    MiauUpdateManifest Function(String)? parseManifest,
    DateTime Function()? now,
    bool Function()? isAndroidRelease,
    bool Function()? isEnabled,
    this.successCooldown = const Duration(hours: 6),
    this.failureCooldown = const Duration(minutes: 15),
    this.timeout = const Duration(seconds: 12),
  }) : _adapters = (
         readPackage: readPackage,
         fetchManifest: fetchManifest,
         launch: launch,
         androidUpdate: androidUpdate,
       ),
       _parse = parseManifest ?? MiauUpdateManifest.parse,
       _now = now ?? DateTime.now,
       _isAndroidRelease = isAndroidRelease ?? _productionRuntime,
       _isEnabled = isEnabled ?? _enabledByUse {
    if (successCooldown.isNegative ||
        failureCooldown.isNegative ||
        timeout <= Duration.zero) {
      throw ArgumentError('Intervalos inválidos de atualização Miau.');
    }
  }

  final MiauUpdateConfig config;
  bool _downloading = false;

  bool get canDownloadInApp => _supported && _adapters.androidUpdate != null;
  final Duration successCooldown, failureCooldown, timeout;
  final ({
    MiauReadInstalledBuild readPackage,
    MiauUpdateFetch fetchManifest,
    Future<bool> Function(Uri)? launch,
    MiauAndroidUpdate? androidUpdate,
  })
  _adapters;
  final MiauUpdateManifest Function(String) _parse;
  final DateTime Function() _now;
  final bool Function() _isAndroidRelease, _isEnabled;
  final _states = <MiauUpdateChannel, _ChannelState>{};

  static const int maxManifestBytes = 24 * 1024;
  static const int _maxVersionCode = 2100000000;
  static final _hash = RegExp(r'^[a-fA-F0-9]{64}$');

  static bool _productionRuntime() =>
      kReleaseMode && defaultTargetPlatform == TargetPlatform.android;
  static bool _enabledByUse() => true;
  bool get _supported => !kIsWeb && _isAndroidRelease() && _isEnabled();

  bool canCheck({MiauUpdateChannel channel = MiauUpdateChannel.official}) =>
      _supported && config.manifestUri(channel) != null;

  static const _unsupported = MiauUpdateResult._(MiauUpdateStatus.unsupported);
  static const _unavailable = MiauUpdateResult._(MiauUpdateStatus.unavailable);

  Future<MiauUpdateResult> check({
    MiauUpdateChannel channel = MiauUpdateChannel.official,
    bool manual = false,
  }) async {
    if (!_supported) return _unsupported;
    final url = config.manifestUri(channel);
    if (url == null) return _unsupported;
    final state = _states.putIfAbsent(channel, _ChannelState.new);
    if (state.inFlight case final pending?) return pending;
    final now = _now();
    if (state.blockedUntil case final until? when now.isBefore(until)) {
      return state.result ?? _unavailable;
    }
    if (!manual && state.result != null && state.checkedAt != null) {
      final cooldown = state.result!.status == MiauUpdateStatus.unavailable
          ? failureCooldown
          : successCooldown;
      final elapsed = now.difference(state.checkedAt!);
      if (!elapsed.isNegative && elapsed < cooldown) return state.result!;
    }
    final pending = _run(channel, url, state);
    state.inFlight = pending;
    try {
      final result = await pending;
      state.checkedAt = _now();
      state.result = result;
      return result;
    } finally {
      state.inFlight = null;
    }
  }

  /// Call from a visible user action; never falls back to a browser.
  Future<bool> downloadAndInstall(
    MiauUpdateResult result, {
    required void Function(double?) onProgress,
  }) async {
    final release = result.release;
    final adapter = _adapters.androidUpdate;
    if (!_supported ||
        adapter == null ||
        release == null ||
        _downloading ||
        !identical(_states[release.channel]?.result, result)) {
      return false;
    }
    _downloading = true;
    try {
      final installed = await _adapters.readPackage().timeout(timeout);
      final installedVersion = _MiauVersion.parse(installed.version);
      final targetVersion = _MiauVersion.parse(release.version)!;
      final currentCode = installed.versionCode;
      final targetCode = release.versionCode;
      if (!_supported ||
          !identical(_states[release.channel]?.result, result) ||
          installed.packageName != config.packageName ||
          installedVersion == null ||
          (targetCode == null
              ? targetVersion.compareTo(installedVersion) <= 0
              : currentCode == null ||
                    currentCode <= 0 ||
                    targetCode <= currentCode ||
                    targetVersion.compareTo(installedVersion) < 0)) {
        return false;
      }
      var active = true;
      try {
        return await adapter(
          release: release,
          installed: installed,
          onProgress: (progress) {
            if (!active) return;
            onProgress(
              progress != null && progress.isFinite
                  ? progress.clamp(0.0, 1.0).toDouble()
                  : null,
            );
          },
        );
      } finally {
        active = false;
      }
    } catch (_) {
      return false;
    } finally {
      _downloading = false;
    }
  }

  /// Legacy external navigation for existing integrations.
  /// Call only in the app's explicit Download button handler. It opens the
  /// verified release URL externally; it never fetches or installs an APK.
  Future<bool> openApk(MiauUpdateResult result) async {
    final release = result.release;
    final launch = _adapters.launch;
    if (!_supported ||
        launch == null ||
        release == null ||
        !identical(_states[release.channel]?.result, result) ||
        release.apkUri !=
            config._expectedApk(release.version, release.channel)) {
      return false;
    }
    try {
      final target =
          release.channel == MiauUpdateChannel.official &&
              config.publicVersionUri != null
          ? Uri.https(
              'github.com',
              '/${config.owner}/${config.repository}/releases/tag/'
                  '${config._tag(release.version, release.channel)}',
            )
          : release.apkUri;
      return await launch(target);
    } catch (_) {
      return false;
    }
  }

  MiauUpdateManifest _parseVersionOnly(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded.length != 4 ||
        decoded['schema'] is! int ||
        decoded['schema'] != 1 ||
        decoded['app'] != (config.manifestApp ?? config.repository) ||
        decoded['versionCode'] is! int ||
        decoded['tag'] is! String) {
      throw const FormatException('Metadados de versão inválidos.');
    }
    final tag = decoded['tag'] as String;
    if (!tag.startsWith(config.versionTagPrefix)) {
      throw const FormatException('Tag de versão inválida.');
    }
    final version = tag.substring(config.versionTagPrefix.length);
    return MiauUpdateManifest(
      version: version,
      apkUrl: config
          ._expectedApk(version, MiauUpdateChannel.official)
          .toString(),
      versionCode: decoded['versionCode'] as int,
      schema: 1,
      tag: tag,
    );
  }

  Future<MiauUpdateResult> _run(
    MiauUpdateChannel channel,
    Uri url,
    _ChannelState state,
  ) async {
    String? localVersion;
    MiauUpdateResult unavailable() => MiauUpdateResult._(
      MiauUpdateStatus.unavailable,
      installedVersion: localVersion,
    );
    try {
      final installed = await _adapters.readPackage().timeout(timeout);
      if (installed.packageName != config.packageName || !_supported) {
        return _unsupported;
      }
      final installedVersion = _MiauVersion.parse(installed.version);
      if (installedVersion == null) return unavailable();
      localVersion = installed.version;
      final response = await _adapters.fetchManifest(url).timeout(timeout);
      if (!_supported) return _unsupported;
      if (response.statusCode == 429 || response.statusCode == 503) {
        final retry = response.retryAfter ?? failureCooldown;
        if (retry > Duration.zero) state.blockedUntil = _now().add(retry);
      }
      if (response.statusCode != 200 ||
          response.body.length > maxManifestBytes ||
          utf8.encode(response.body).length > maxManifestBytes) {
        return unavailable();
      }
      final manifest =
          channel == MiauUpdateChannel.official &&
              config.publicVersionUri != null
          ? _parseVersionOnly(response.body)
          : _parse(response.body);
      final version = _MiauVersion.parse(manifest.version);
      final expected = config._expectedApk(manifest.version, channel);
      final code = manifest.versionCode;
      final legacy = manifest.schema == 1 && (code == null || code == 0);
      if (version == null ||
          (channel == MiauUpdateChannel.official &&
              version.prerelease.isNotEmpty) ||
          (channel == MiauUpdateChannel.beta && version.prerelease.isEmpty) ||
          (manifest.schema != null && manifest.schema != 1) ||
          (manifest.schema == 1 && manifest.tag == null) ||
          (manifest.tag != null &&
              manifest.tag != config._tag(manifest.version, channel)) ||
          (manifest.app != null &&
              manifest.app != (config.manifestApp ?? config.repository)) ||
          manifest.apkUrl != expected.toString() ||
          (manifest.checksumUrl != null &&
              manifest.checksumUrl != '$expected.sha256') ||
          (manifest.sha256 != null && !_hash.hasMatch(manifest.sha256!)) ||
          (manifest.signingCertificateSha256 != null &&
              !_hash.hasMatch(manifest.signingCertificateSha256!)) ||
          (legacy &&
              (!config.allowLegacyWithoutVersionCode ||
                  channel != MiauUpdateChannel.official)) ||
          (!legacy && (code == null || code <= 0 || code > _maxVersionCode))) {
        return unavailable();
      }
      final comparison = version.compareTo(installedVersion);
      final current = MiauUpdateResult._(
        MiauUpdateStatus.current,
        installedVersion: localVersion,
        latestVersion: manifest.version,
      );
      if (legacy) {
        if (comparison <= 0) return current;
      } else {
        final currentCode = installed.versionCode;
        if (currentCode == null ||
            currentCode <= 0 ||
            currentCode > _maxVersionCode) {
          return unavailable();
        }
        if (comparison < 0 || code! <= currentCode) return current;
      }
      return MiauUpdateResult._(
        MiauUpdateStatus.available,
        installedVersion: localVersion,
        latestVersion: manifest.version,
        release: MiauUpdateRelease._(
          channel: channel,
          version: manifest.version,
          apkUri: expected,
          versionCode: legacy ? null : code,
          notes: manifest.notes,
          sha256: manifest.sha256,
          signingCertificateSha256: manifest.signingCertificateSha256,
        ),
      );
    } catch (_) {
      return unavailable();
    }
  }
}

class _MiauVersion implements Comparable<_MiauVersion> {
  const _MiauVersion(this.numbers, this.prerelease);

  final List<int> numbers;
  final List<String> prerelease;
  static final _format = RegExp(
    r'^(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})'
    r'(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?$',
  );
  static final _numeric = RegExp(r'^[0-9]+$');

  static _MiauVersion? parse(String value) {
    if (value.length > 64) return null;
    final match = _format.firstMatch(value);
    if (match == null || match.end != value.length) return null;
    final prerelease = match[4]?.split('.') ?? const <String>[];
    if (prerelease.any(
      (id) => id.length > 1 && id.startsWith('0') && _numeric.hasMatch(id),
    )) {
      return null;
    }
    return _MiauVersion([
      for (var index = 1; index <= 3; index++) int.parse(match[index]!),
    ], prerelease);
  }

  @override
  int compareTo(_MiauVersion other) {
    for (var index = 0; index < numbers.length; index++) {
      final compare = numbers[index].compareTo(other.numbers[index]);
      if (compare != 0) return compare;
    }
    if (prerelease.isEmpty || other.prerelease.isEmpty) {
      return other.prerelease.isEmpty ? (prerelease.isEmpty ? 0 : -1) : 1;
    }
    final count = prerelease.length < other.prerelease.length
        ? prerelease.length
        : other.prerelease.length;
    for (var index = 0; index < count; index++) {
      final a = prerelease[index];
      final b = other.prerelease[index];
      final an = _numeric.hasMatch(a);
      final bn = _numeric.hasMatch(b);
      final compare = an && bn
          ? (a.length == b.length
                ? a.compareTo(b)
                : a.length.compareTo(b.length))
          : (an == bn ? a.compareTo(b) : (an ? -1 : 1));
      if (compare != 0) return compare;
    }
    return prerelease.length.compareTo(other.prerelease.length);
  }
}
