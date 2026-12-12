import 'dart:html' as html;

String getLocationHref() {
  try {
    return html.window.location.href;
  } catch (_) {
    return Uri.base.toString();
  }
}

void redirectLocation(String url) {
  // will open in another tab
  try {
    html.window.open(url, '_blank');
  } catch (_) {}
}

void replaceLocation(String url, {bool removeSlash = false}) {
  try {
    final finalUrl = removeSlash ? _stripTrailingSlash(url) : url;
    // Use replace OR assign; but don't pushState afterwards.
    html.window.location.replace(finalUrl);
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
    final currentHref = html.window.location.href;
    final newUrl = Uri.parse(currentHref).replace(path: path).toString();
    html.window.history.pushState(null, '', newUrl);
  } catch (_) {}
}


void replaceBrowserPath(String path) {
  html.window.history.replaceState(null, '', '${html.window.location.origin}$path');
}
