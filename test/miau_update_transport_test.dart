import 'package:flutter_test/flutter_test.dart';
import 'package:miau_sdk/src/miau_update_transport.dart';
import 'package:miau_sdk/src/miau_update_transport_policy.dart';

void main() {
  const expected =
      'https://github.com/claralimasilva/miaugic/releases/latest/download/version.json';
  final source = Uri.parse(expected);
  final release = Uri.parse(
    'https://github.com/claralimasilva/miaugic/releases/download/v1.0.0/version.json',
  );
  final cdns = [
    Uri.parse(
      'https://release-assets.githubusercontent.com/github-production-release-asset/123/a-b?sig=sample',
    ),
    Uri.parse(
      'https://objects.githubusercontent.com/github-production-release-asset-2e65be/123/a-b?sig=sample',
    ),
  ];

  test('accepts official and Pages endpoints only at exact initial paths', () {
    expect(isCanonicalMiauManifest(source), isTrue);
    for (final page in ['version.json', 'version-beta.json']) {
      expect(
        isCanonicalMiauManifest(
          Uri.parse('https://claralimasilva.github.io/miaugic/$page'),
        ),
        isTrue,
      );
    }
    for (final url in [
      expected.replaceFirst('https', 'http'),
      expected.replaceFirst('github.com', 'github.com.example.net'),
      expected.replaceFirst('github.com', 'github.com:444'),
      expected.replaceFirst('github.com', 'user@github.com'),
      expected.replaceFirst('/version.json', '%2Fversion.json'),
      '$expected?token=something',
      '$expected#fragment',
      release.toString(),
    ]) {
      expect(isCanonicalMiauManifest(Uri.parse(url)), isFalse, reason: url);
    }
  });

  test('GitHub latest may use same repo stable tag then signed CDN, not arbitrary redirects', () {
    bool allows(Uri current, Uri target) => permitsMiauManifestRedirect(
      origin: source,
      current: current,
      target: target,
    );
    expect(allows(source, release), isTrue);
    for (final cdn in cdns) {
      expect(allows(release, cdn), isTrue);
      expect(allows(cdn, release), isFalse);
    }
    for (final invalid in [
      release.toString().replaceFirst(
        'claralimasilva/miaugic',
        'claralimasilva/other',
      ),
      release.toString().replaceFirst('version.json', 'miaugic.apk'),
      release.toString().replaceFirst('v1.0.0', 'v1.0.0-beta.1'),
      'https://evil.test/version.json',
      cdns.first.toString().replaceFirst(
        'githubusercontent.com',
        'githubusercontent.com.evil.test',
      ),
      cdns.first.toString().replaceFirst(
        '/github-production-release-asset/',
        '/other/',
      ),
    ]) {
      expect(allows(source, Uri.parse(invalid)), isFalse, reason: invalid);
    }
  });

  test(
    'public transport rejects a non-GitHub URI before any request',
    () async {
      await expectLater(
        fetchPublicMiauManifest(
          Uri.parse('https://example.invalid/version.json'),
        ),
        throwsFormatException,
      );
    },
  );
}
