import 'dart:convert';
import 'dart:io';

import 'miau_update.dart';
import 'miau_update_transport_policy.dart';

/// Credential-free HTTPS for the SDK's canonical, public GitHub feeds.
Future<MiauUpdateResponse> fetchPublicMiauManifest(Uri uri) async {
  if (!isCanonicalMiauManifest(uri)) {
    throw const FormatException('Endereço do manifesto inválido.');
  }
  final client = HttpClient();
  final watch = Stopwatch()..start();
  const deadline = Duration(seconds: 8);
  Duration remaining() {
    final time = deadline - watch.elapsed;
    if (time <= Duration.zero) {
      throw const HttpException('Tempo esgotado ao consultar manifesto.');
    }
    return time;
  }

  try {
    var current = uri;
    for (var redirects = 0; redirects <= 3; redirects++) {
      final request = await client.getUrl(current).timeout(remaining());
      request.followRedirects = false;
      request.persistentConnection = false;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(remaining());

      if (const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        final target = location == null ? null : current.resolve(location);
        if (target == null ||
            !permitsMiauManifestRedirect(
              origin: uri,
              current: current,
              target: target,
            )) {
          throw const FormatException('Redirecionamento não permitido.');
        }
        // Do not read untrusted redirect bodies. Force the connection closed
        // below, and ask the server to close this redirect response as well.
        current = target;
        continue;
      }

      if (response.statusCode != 200) {
        return MiauUpdateResponse(
          response.statusCode,
          '',
          retryAfter: _retryAfter(
            response.headers.value(HttpHeaders.retryAfterHeader),
          ),
        );
      }
      if (response.contentLength > MiauUpdateClient.maxManifestBytes) {
        throw const FormatException('Manifesto muito longo.');
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(remaining())) {
        remaining(); // The total deadline also applies to a trickling body.
        if (bytes.length + chunk.length > MiauUpdateClient.maxManifestBytes) {
          throw const FormatException('Manifesto muito longo.');
        }
        bytes.addAll(chunk);
      }
      remaining();
      return MiauUpdateResponse(200, utf8.decode(bytes));
    }
    throw const FormatException('Redirecionamentos demais.');
  } finally {
    client.close(force: true);
  }
}

Duration? _retryAfter(String? header) {
  if (header == null) return null;
  final seconds = int.tryParse(header);
  if (seconds != null && seconds >= 0) {
    return Duration(seconds: seconds > 86400 ? 86400 : seconds);
  }
  try {
    final wait = HttpDate.parse(header).difference(DateTime.now());
    if (wait.isNegative) return Duration.zero;
    return wait > const Duration(days: 1) ? const Duration(days: 1) : wait;
  } on FormatException {
    return null;
  }
}
