final _owner = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9-]*$');
final _repo = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]*$');
final _tag = RegExp(r'^v[0-9]+\.[0-9]+\.[0-9]+$');
final _cdnPath = RegExp(
  r'^/github-production-release-asset(?:-2e65be)?/[0-9]+/[0-9a-fA-F-]+$',
);

bool _cleanHttps(Uri uri) =>
    uri.scheme == 'https' &&
    uri.userInfo.isEmpty &&
    !uri.hasPort &&
    !uri.hasFragment;

bool _canonicalPath(Uri uri) =>
    uri.toString() == Uri.https(uri.host, uri.path).toString();

/// Exact, credential-free URL for a dedicated public metadata deployment.
bool isMiauVersionOnlyFeed(Uri uri) =>
    _cleanHttps(uri) &&
    !uri.hasQuery &&
    _canonicalPath(uri) &&
    RegExp(r'^[a-z0-9][a-z0-9-]*\.vercel\.app$').hasMatch(uri.host) &&
    uri.path == '/version.json';

bool isCanonicalMiauManifest(Uri uri) {
  if (isMiauVersionOnlyFeed(uri)) return true;
  if (!_cleanHttps(uri) || uri.hasQuery || !_canonicalPath(uri)) return false;
  final segments = uri.pathSegments;
  if (uri.host == 'github.com') {
    return segments.length == 6 &&
        _owner.hasMatch(segments[0]) &&
        _repo.hasMatch(segments[1]) &&
        segments[2] == 'releases' &&
        segments[3] == 'latest' &&
        segments[4] == 'download' &&
        segments[5] == 'version.json';
  }
  const githubPages = '.github.io';
  return uri.host.endsWith(githubPages) &&
      _owner.hasMatch(
        uri.host.substring(0, uri.host.length - githubPages.length),
      ) &&
      segments.length == 2 &&
      _repo.hasMatch(segments[0]) &&
      const {'version.json', 'version-beta.json'}.contains(segments[1]);
}

bool permitsMiauManifestRedirect({
  required Uri origin,
  required Uri current,
  required Uri target,
}) {
  if (!isCanonicalMiauManifest(origin) ||
      origin.host != 'github.com' ||
      current.host != 'github.com' ||
      !_cleanHttps(target)) {
    return false;
  }
  if (const {
    'release-assets.githubusercontent.com',
    'objects.githubusercontent.com',
  }.contains(target.host)) {
    // The signed asset URL is supplied by an HTTPS GitHub release endpoint.
    // No redirects from this CDN response are allowed.
    return _cdnPath.hasMatch(target.path);
  }
  if (target.host != 'github.com' ||
      target.hasQuery ||
      !_canonicalPath(target)) {
    return false;
  }
  final segments = target.pathSegments;
  return segments.length == 6 &&
      segments[0] == origin.pathSegments[0] &&
      segments[1] == origin.pathSegments[1] &&
      segments[2] == 'releases' &&
      segments[3] == 'download' &&
      _tag.hasMatch(segments[4]) &&
      segments[5] == 'version.json';
}
