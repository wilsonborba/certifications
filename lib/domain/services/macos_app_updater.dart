import 'dart:convert';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:http/http.dart' as http;

import '../models/linux_update.dart';

/// Reads public release metadata and runs verified in-place macOS self-updates
/// (`AS3.DESKTOP.AUTOUPDATE.01`) via [AsodyaDesktopUpdater].
class MacosAppUpdater {
  const MacosAppUpdater();

  static const _path = '/apps/certifications/v1/downloads/macos';
  static final metadataUri = Uri.https('api.asodya.com', _path);
  static final downloadUri = Uri.https(
    'api.asodya.com',
    '$_path/development.zip',
  );
  static final installerDmgUri = Uri.https(
    'api.asodya.com',
    '$_path/installer.dmg',
  );

  static const AsodyaDesktopUpdateConfig config = AsodyaDesktopUpdateConfig(
    appSlug: 'certifications',
    linuxExecutableName: 'certifications',
    macosBundleId: 'com.asodya.certifications',
    macosAppBundleName: 'Certifications.app',
  );

  static bool _allowedPath(Object? raw) =>
      raw == downloadUri.path || raw == installerDmgUri.path;

  static bool _allowedFilename(Object? raw) {
    if (raw is! String) return false;
    return RegExp(
      r'^certifications-(?:\d+\.\d+\.\d+-)?macos-universal-development\.(?:zip|dmg)$',
    ).hasMatch(raw);
  }

  Future<AsodyaDesktopRelease?> checkRelease(http.Client client) async {
    final response = await client
        .get(metadataUri)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw const LinuxUpdateFailure('network');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const LinuxUpdateFailure('metadata');
    }
    final value = decoded['data'] ?? decoded;
    if (value is! Map<String, dynamic> || value['platform'] != 'macos') {
      throw const LinuxUpdateFailure('metadata');
    }
    if (value['available'] == false) return null;
    final size = value['size_bytes'];
    final checksum = value['sha256'];
    final rawUrl = value['download_url'] ?? value['download_path'];
    if (value['available'] != true ||
        !_allowedPath(rawUrl) ||
        !_allowedFilename(value['filename']) ||
        size is! int ||
        size <= 0 ||
        size > 512 * 1024 * 1024 ||
        checksum is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(checksum)) {
      throw const LinuxUpdateFailure('metadata');
    }
    try {
      return parseAsodyaDesktopRelease(
        decoded: value,
        platform: AsodyaDesktopPlatform.macos,
        config: config,
      );
    } on FormatException {
      throw const LinuxUpdateFailure('metadata');
    }
  }

  Future<LinuxBuild?> check(http.Client client) async {
    final release = await checkRelease(client);
    if (release == null) return null;
    final buildNum = int.tryParse(release.buildNumber ?? '') ?? 1;
    return LinuxBuild.fromJson({
      'version': release.version,
      'build_number': buildNum,
    });
  }

  Future<AsodyaDesktopInstallOutcome> installAndRestart(
    AsodyaDesktopRelease release, {
    AsodyaDesktopUpdateProgressCallback? onProgress,
    http.Client? client,
  }) {
    return AsodyaDesktopUpdater().installAndRestart(
      config: config,
      release: release,
      onProgress: onProgress,
      client: client,
    );
  }
}
