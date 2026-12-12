import 'dart:async';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/presentation/widgets/auth/native_login_screen.dart';
import 'package:url_launcher/url_launcher.dart';

String getLocationHref() => 'https://certifications.asodya.com/';
void redirectLocation(String url) {
  if (NativeAuthService.instance.pending &&
      Uri.parse(url).host == 'auth.asodya.com') {
    NavigationService.push(const NativeLoginScreen());
  }
  unawaited(launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication));
}

void replaceLocation(String url, {bool removeSlash = false}) =>
    redirectLocation(url);
void updatePathWeb(String path) {}
void replaceBrowserPath(String path) {}
