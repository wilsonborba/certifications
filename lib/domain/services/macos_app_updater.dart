import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/linux_update.dart';

/// Reads public release metadata; macOS installs through the official ZIP.
class MacosAppUpdater {
  const MacosAppUpdater();

  static const _path = '/apps/certifications/v1/downloads/macos';
  static final metadataUri = Uri.https('api.asodya.com', _path);
  static final downloadUri = Uri.https(
    'api.asodya.com',
    '$_path/development.zip',
  );

  Future<LinuxBuild?> check(http.Client client) async {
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
    if (value['available'] != true ||
        value['download_url'] != downloadUri.path ||
        value['filename'] != 'certifications-macos-universal-development.zip' ||
        size is! int ||
        size <= 0 ||
        size > 512 * 1024 * 1024 ||
        checksum is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(checksum)) {
      throw const LinuxUpdateFailure('metadata');
    }
    return LinuxBuild.fromJson(value);
  }
}
