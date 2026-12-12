import 'package:web/web.dart' as web;

String getLocationHref() {
  try {
    return web.window.location.href;
  } catch (_) {
    return Uri.base.toString();
  }
}

void redirectLocation(String url) {
  // will open in another tab
  try {
    web.window.open(url, '_blank');
  } catch (_) {}
}

void replaceLocation(String url, {bool removeSlash = false}) {
  try {
    final finalUrl = removeSlash ? _stripTrailingSlash(url) : url;
    // Use replace OR assign; but don't pushState afterwards.
    web.window.location.replace(finalUrl);
  } catch (_) {}
}

String _stripTrailingSlash(String url) {
  final uri = Uri.parse(url);

  // Don’t touch bare host (/, /?query, /#hash); browsers expect a slash there.
  if (uri.path.isEmpty || uri.path == '/') return url;

  final newPath = uri.path.replaceFirst(RegExp(r'/+$'), '');
  return uri.replace(path: newPath).toString();
}

void updatePathWeb(String path) {
  try {
    final currentHref = web.window.location.href;
    final newUrl = Uri.parse(currentHref).replace(path: path).toString();
    web.window.history.pushState(null, '', newUrl);
  } catch (_) {}
}

void replaceBrowserPath(String path) {
  web.window.history.replaceState(
    null,
    '',
    '${web.window.location.origin}$path',
  );
}
