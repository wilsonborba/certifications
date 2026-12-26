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

  /// Build / deployment timestamp displayed in footers and info views.
  static const String buildVersion = String.fromEnvironment(
    'BUILD_TIMESTAMP',
    defaultValue: 'development',
  );

  /// Build name, such as `2.5.3`, set by the build script.
  static const String buildName = String.fromEnvironment(
    'BUILD_NAME',
    defaultValue: '2.5.3',
  );

  static const int buildNumber = int.fromEnvironment('BUILD_NUMBER');

  /// Parsed deployment instant when [buildVersion] carries a valid timestamp.
  static DateTime? get deployedAt => parseBuildTimestamp(buildVersion);

  /// Parses an ISO 8601 or ICT timestamp string into a [DateTime], or null for
  /// unbuilt development checkouts.
  static DateTime? parseBuildTimestamp(String timestamp) {
    final normalized = timestamp
        .trim()
        .replaceFirst(RegExp(r' ICT$'), '+07:00')
        .replaceFirst(RegExp(r' \+07$'), '+07:00');
    return DateTime.tryParse(normalized);
  }

  /// Normalizes a semantic version string by stripping any leading `v`/`V`.
  static String normalizeVersion(String version) {
    final trimmed = version.trim();
    if (trimmed.isEmpty) return '0.0.0';
    return trimmed.replaceFirst(RegExp(r'^[vV]+'), '');
  }

  /// Canonical single-line version stamp (Rule 29):
  /// `v{version} · YYYY-MM-DD HH:mm:ss ICT`.
  static String get buildLabel => formatBuildLabel(buildName, buildVersion);

  static String formatBuildLabel(String version, String timestamp) {
    final normalizedVersion = normalizeVersion(version);
    final parsed = parseBuildTimestamp(timestamp);
    if (parsed == null) {
      return 'v$normalizedVersion \u00B7 $timestamp';
    }
    final ict = parsed.toUtc().add(const Duration(hours: 7));
    String two(int n) => n.toString().padLeft(2, '0');
    final year = ict.year.toString().padLeft(4, '0');
    final stamp =
        '$year-${two(ict.month)}-${two(ict.day)} '
        '${two(ict.hour)}:${two(ict.minute)}:${two(ict.second)} ICT';
    return 'v$normalizedVersion \u00B7 $stamp';
  }

  // ASODYA URLS

  String get ASODYA_MAIN_DOMAIN => 'asodya.com';

  String get asodyaMainUrl => 'https://$ASODYA_MAIN_DOMAIN';

  String get asodyaAboutUrl => '$asodyaMainUrl/about';

  String get asodyaPrivacyUrl => '$asodyaMainUrl/privacy-policy';

  String get asodyaTermsUrl => '$asodyaMainUrl/terms-of-service';

  String get asodyaConsentUrl => '$asodyaMainUrl/consent';

  String get asodyaSupportsUrl => 'https://supports.$ASODYA_MAIN_DOMAIN';

  String get asodyaCertificationsSupportUrl =>
      '$asodyaSupportsUrl?app=certifications';

  String get asodyaProfileUrl => 'https://profile.$ASODYA_MAIN_DOMAIN';

  String get ASODYA_API_URL => developmentMode
      ? 'http://198.51.100.10:8101'
      : 'https://api.$ASODYA_MAIN_DOMAIN';

  String get ASODYA_AUTH_URL => developmentMode
      ? 'http://198.51.100.10:8100'
      : 'https://auth.$ASODYA_MAIN_DOMAIN';

  String get ASODYA_AUTH_LOGIN_URL => '$ASODYA_AUTH_URL/log_in';
  String get ASODYA_AUTH_SIGNUP_URL => '$ASODYA_AUTH_URL/sign_up';

  /// Shared user avatar URL strictly under `/user/avatar/v1/{user_uuid_id}`
  /// (ASB.2, never `/apps/profile/`).
  Uri userAvatarUri(String userUuidId) => Uri.parse(
    '$ASODYA_API_URL/user/avatar/v1/${Uri.encodeComponent(userUuidId.trim())}',
  );

  /// Legal consent endpoints hosted centrally by `domain_api` (ASB.2 / AS3.NATIVE.01).
  Uri get legalStatusUri =>
      Uri.parse('$ASODYA_API_URL/apps/domain/v1/legal/status');

  Uri get legalAcceptUri =>
      Uri.parse('$ASODYA_API_URL/apps/domain/v1/legal/accept');

  final String imgsPath = "lib/presentation/assets/img/";

  String get currentAppUrl {
    if (!developmentMode) {
      return "https://certifications.$ASODYA_MAIN_DOMAIN";
    }
    final base = Uri.base;
    if (base.hasScheme && base.hasAuthority) {
      return base.replace(path: '', query: '', fragment: '').toString();
    }
    return "http://198.51.100.10:8102";
  }

  Map<String, dynamic> get applicationInfo => ApplicationInfo(
    name: "Certifications",
    description:
        "Certifications turns study material into grounded quizzes and shareable completion certificates.",
    logoImageUrl: "$currentAppUrl/icons/Icon-512.png",
    urlApp: currentAppUrl,
    twoFaAuth: false,
    primaryColor: "#7C3AED",
    secondaryColor: "#247A00",
    tertiaryColor: "#0284C7",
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
