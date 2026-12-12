import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/my_encryption.dart';

/// Installed sessions live in RAM. Closing the application requires sign-in again.
class NativeAuthService {
  static final instance = NativeAuthService();
  String? _id, _secret, _sid, _csrf;
  DateTime? _started;
  bool get pending => _id != null;
  bool get signedIn => _sid != null && _csrf != null;
  String? cookie(String name) => name == 'csrf'
      ? _csrf
      : name == 'sid'
      ? _sid
      : null;
  void clear() {
    _sid = _csrf = null;
  }

  Map<String, String> headers(Uri uri) {
    if (!signedIn ||
        uri.origin != Uri.parse(app_settings.ASODYA_API_URL).origin)
      return {};
    return {'cookie': 'sid=$_sid; csrf=$_csrf', 'x-csrf-token': _csrf!};
  }

  Future<String> loginUrl() async {
    final random = Random.secure();
    String encode(List<int> bytes) =>
        base64UrlEncode(bytes).replaceAll('=', '');
    _id = encode(List.generate(32, (_) => random.nextInt(256)));
    final secret = List.generate(32, (_) => random.nextInt(256));
    _secret = encode(secret);
    _started = DateTime.now();
    final context = {
      ...app_settings.applicationInfo,
      'url_app': '',
      'handoff_id': _id,
      'challenge': encode(sha256.convert(secret).bytes),
      'platform': defaultTargetPlatform == TargetPlatform.android
          ? 'android'
          : 'linux',
    };
    final encrypted = await MyEncryption().encryptPayload(jsonEncode(context));
    if (encrypted == null) throw StateError('Sign in is unavailable.');
    return Uri.parse(
      app_settings.ASODYA_AUTH_LOGIN_URL,
    ).replace(queryParameters: {'app_context': encrypted}).toString();
  }

  Future<bool> finish({http.Client? client}) async {
    if (_id == null ||
        _started == null ||
        DateTime.now().difference(_started!) >= const Duration(minutes: 30)) {
      _id = _secret = null;
      throw StateError('This sign in expired. Start again.');
    }
    final owned = client == null;
    final transport = client ?? http.Client();
    try {
      final response = await transport.post(
        Uri.parse('${app_settings.ASODYA_API_URL}/apps/api/v1/exchange'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'app_id': 'certifications',
          'handoff_id': _id,
          'secret': _secret,
        }),
      );
      final body = jsonDecode(response.body) as Map;
      final data = body['data'] is Map ? body['data'] as Map : body;
      if (response.statusCode != 200) return false;
      final sid = data['session_id'], csrf = data['csrf_token'];
      if (sid is! String || csrf is! String || sid.isEmpty || csrf.isEmpty)
        return false;
      _sid = sid;
      _csrf = csrf;
      _id = _secret = null;
      return true;
    } finally {
      if (owned) transport.close();
    }
  }
}
