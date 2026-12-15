import 'dart:convert';
import 'dart:async';
import 'package:certifications/dal/local/native_session_store.dart';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/my_encryption.dart';

/// Installed sessions use OS secure storage. No plaintext fallback exists.
class NativeAuthService {
  NativeAuthService({NativeSessionStore? store})
    : _store = store ?? SecureNativeSessionStore();
  static final instance = NativeAuthService();
  final NativeSessionStore _store;
  String matchCode = '';
  int _generation = 0;
  Future<void> _storageTail = Future<void>.value();
  Future<T> _storage<T>(Future<T> Function() operation) {
    final result = Completer<T>();
    _storageTail = _storageTail.then((_) async {
      try {
        result.complete(await operation());
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }

  Future<void> initialize() async {
    try {
      final raw = await _storage(
        () => _store.read().timeout(const Duration(seconds: 3)),
      );
      if (raw == null) return;
      final value = jsonDecode(raw) as Map;
      if (value['type'] == 'pending') {
        final id = value['handoff_id'], secret = value['secret'];
        final started = DateTime.tryParse('${value['started_at']}');
        if (id is String &&
            secret is String &&
            started != null &&
            DateTime.now().difference(started) < const Duration(minutes: 30)) {
          _id = id;
          _secret = secret;
          _started = started;
          matchCode = '${value['match_code'] ?? ''}';
        }
        return;
      }
      final sid = value['session_id'], csrf = value['csrf_token'];
      if (sid is String &&
          sid.isNotEmpty &&
          csrf is String &&
          csrf.isNotEmpty) {
        _sid = sid;
        _csrf = csrf;
      }
    } catch (_) {
      _sid = _csrf = null;
    }
  }

  String? _id, _secret, _sid, _csrf;
  DateTime? _started;
  bool get pending => _id != null;
  bool get signedIn => _sid != null && _csrf != null;
  String? cookie(String name) => name == 'csrf'
      ? _csrf
      : name == 'sid'
      ? _sid
      : null;
  Future<void> clear() async {
    _generation++;
    _sid = _csrf = _id = _secret = null;
    await _storage(_store.delete);
  }

  Map<String, String> headers(Uri uri) {
    if (!signedIn ||
        uri.origin != Uri.parse(app_settings.ASODYA_API_URL).origin) {
      return {};
    }
    return {'cookie': 'sid=$_sid; csrf=$_csrf', 'x-csrf-token': _csrf!};
  }

  Future<String> loginUrl() async {
    final random = Random.secure();
    String encode(List<int> bytes) =>
        base64UrlEncode(bytes).replaceAll('=', '');
    final generation = ++_generation;
    _id = encode(List.generate(32, (_) => random.nextInt(256)));
    final secret = List.generate(32, (_) => random.nextInt(256));
    _secret = encode(secret);
    _started = DateTime.now();
    final digest = sha256.convert(secret).bytes;
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final bits = (digest[0] << 16) | (digest[1] << 8) | digest[2];
    matchCode = [
      19,
      14,
      9,
      4,
    ].map((shift) => alphabet[(bits >> shift) & 31]).join();
    final context = {
      ...app_settings.applicationInfo,
      'url_app': '',
      'handoff_id': _id,
      'challenge': encode(sha256.convert(secret).bytes),
      'platform': switch (defaultTargetPlatform) {
        TargetPlatform.android => 'android',
        TargetPlatform.linux => 'linux',
        TargetPlatform.macOS => 'macos',
        TargetPlatform.iOS => 'ios',
        _ => throw UnsupportedError(
          'Installed sign in is unavailable on this platform.',
        ),
      },
    };
    final encrypted = await MyEncryption().encryptPayload(jsonEncode(context));
    if (encrypted == null) throw StateError('Sign in is unavailable.');
    try {
      await _storage(() async {
        if (generation != _generation) {
          throw StateError('Sign in was cancelled.');
        }
        await _store.write(
          jsonEncode({
            'type': 'pending',
            'handoff_id': _id,
            'secret': _secret,
            'started_at': _started!.toUtc().toIso8601String(),
            'match_code': matchCode,
          }),
        );
      });
    } catch (_) {
      if (generation == _generation) {
        _id = _secret = null;
        _started = null;
        matchCode = '';
      }
      rethrow;
    }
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
    final generation = _generation;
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
      if (response.statusCode != 200 || generation != _generation) return false;
      final sid = data['session_id'], csrf = data['csrf_token'];
      if (sid is! String || csrf is! String || sid.isEmpty || csrf.isEmpty) {
        return false;
      }
      final persisted = await _storage(() async {
        if (generation != _generation) return false;
        await _store.write(jsonEncode({'session_id': sid, 'csrf_token': csrf}));
        if (generation != _generation) {
          await _store.delete();
          return false;
        }
        return true;
      });
      if (!persisted || generation != _generation) return false;
      _sid = sid;
      _csrf = csrf;
      _id = _secret = null;
      return true;
    } finally {
      if (owned) transport.close();
    }
  }
}
