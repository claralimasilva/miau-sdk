import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_sdk/src/miau_update.dart';
import 'package:miau_sdk/src/miau_update_transport.dart';

void main() {
  test(
    'PWA cannot run the updater even if Android detection is forced',
    () async {
      final client = MiauUpdateClient(
        config: MiauUpdateConfig(
          packageName: 'com.clara.miaugic',
          owner: 'claralimasilva',
          repository: 'miaugic',
          apkAsset: 'miaugic.apk',
          betaEnabled: true,
        ),
        readPackage: () async => throw StateError('Must not read the package'),
        fetchManifest: (_) async =>
            throw StateError('Must not use the network'),
        launch: (_) async => throw StateError('Must not launch an APK'),
        isAndroidRelease: () => true,
      );
      for (final channel in MiauUpdateChannel.values) {
        final result = await client.check(channel: channel, manual: true);
        expect(result.status, MiauUpdateStatus.unsupported);
        expect(await client.openApk(result), isFalse);
      }
      expect(
        (await fetchPublicMiauManifest(
          client.config.manifestUri(MiauUpdateChannel.official)!,
        )).statusCode,
        501,
      );
    },
    skip: !kIsWeb,
  );
}
