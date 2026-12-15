// ignore_for_file: non_constant_identifier_names

import 'package:certifications/domain/models/application_info.dart';

class Settings {
  // accessible from outside

  /// Authentication consumes the same public app-context contract as the
  /// other Flutter applications. This is protocol configuration, not a theme
  /// or runtime environment value.
  final String FERNET_KEY_SECRET =
      'mEt5jdm9aTbUYnjhQM_tY_CTQL-JvXe0u9VdKEM2KmY=';

  /// Non-secret frontend behavior belongs in settings, not in an environment
  /// file or compiler flag. Switch this only when preparing a production build.
  static const bool _envDev = bool.fromEnvironment(
    'DEVELOPMENT_MODE',
    defaultValue: false,
  );
  final bool developmentMode = _envDev;

  /// Build / deployment timestamp displayed in footers and info views
  static const String buildVersion = String.fromEnvironment(
    'BUILD_TIMESTAMP',
    defaultValue: 'development',
  );

  /// Build name, such as `1.0.0`, set by the build script.
  static const String buildName = String.fromEnvironment(
    'BUILD_NAME',
    defaultValue: '2.4.0',
  );

  static const int buildNumber = int.fromEnvironment('BUILD_NUMBER');

  /// The build label of the footer, as Annotations shows it.
  static String get buildLabel => formatBuildLabel(buildName, buildVersion);

  static String formatBuildLabel(String version, String timestamp) {
    final normalized = timestamp
        .replaceFirst(RegExp(r' ICT$'), '+07:00')
        .replaceFirst(RegExp(r' \+07$'), '+07:00');
    final parsed = DateTime.tryParse(normalized);
    if (parsed == null) return 'v$version · $timestamp';
    final bangkok = parsed.toUtc().add(const Duration(hours: 7));
    final displayed = bangkok
        .toIso8601String()
        .substring(0, 19)
        .replaceFirst('T', ' ');
    return 'v$version · $displayed ICT';
  }

  // ASODYA URLS

  String get ASODYA_MAIN_DOMAIN => 'asodya.com';

  String get ASODYA_API_URL => developmentMode
      ? 'http://192.168.1.103:8101'
      : 'https://api.$ASODYA_MAIN_DOMAIN';

  String get ASODYA_AUTH_URL => developmentMode
      ? 'http://192.168.1.103:8100'
      : 'https://auth.$ASODYA_MAIN_DOMAIN';

  String get ASODYA_AUTH_LOGIN_URL => '$ASODYA_AUTH_URL/log_in';
  String get ASODYA_AUTH_SIGNUP_URL => '$ASODYA_AUTH_URL/sign_up';

  final String imgsPath = "lib/presentation/assets/img/";

  String get currentAppUrl {
    if (!developmentMode) {
      return "https://certifications.$ASODYA_MAIN_DOMAIN";
    }
    final base = Uri.base;
    if (base.hasScheme && base.hasAuthority) {
      return base.replace(path: '', query: '', fragment: '').toString();
    }
    return "http://192.168.1.103:8102";
  }

  Map<String, dynamic> get applicationInfo => ApplicationInfo(
    name: "Certifications",
    description:
        "Certifications is a secure and user-friendly platform for getting certifications.",
    logoImageUrl:
        "https://res.cloudinary.com/dhncdmb2t/image/upload/v1761907623/temp_logo_tw3grt.png",
    urlApp: currentAppUrl,
    twoFaAuth: false,
    primaryColor: "#3498db",
    secondaryColor: "#2ecc71",
    tertiaryColor: "#e74c3c",
    quartaryColor: null,
    createdAt: DateTime.now().toIso8601String(),
  ).toJson();

  static final Settings _instance = Settings._internal();

  Settings._internal();

  factory Settings() {
    return _instance;
  }

  Future<void> init() async {}
}

Settings get app_settings => Settings();
