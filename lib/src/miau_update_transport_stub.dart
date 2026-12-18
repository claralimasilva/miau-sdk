import 'miau_update.dart';

/// No network on the web; APK updates are not a PWA feature.
Future<MiauUpdateResponse> fetchPublicMiauManifest(Uri _) async =>
    const MiauUpdateResponse(501, '');
