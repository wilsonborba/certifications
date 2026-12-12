import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
String getLocationHref() => 'https://certifications.asodya.com/';
void redirectLocation(String url) {
  unawaited(launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication));
}
void replaceLocation(String url, {bool removeSlash = false}) => redirectLocation(url);
void updatePathWeb(String path) {}
void replaceBrowserPath(String path) {}
