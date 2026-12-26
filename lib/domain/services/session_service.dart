import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/dal/remote/api_adapter.dart';

enum SessionStatus { loading, authenticated, anonymous, unavailable }

/// Identity comes from the gateway's validated session, never a local flag.
class SessionService extends ChangeNotifier {
  SessionService({ApiAdapter? adapter})
    : _adapter = adapter ?? ApiAdapter(),
      _nativeCredentials = adapter == null && !kIsWeb;
  static final instance = SessionService();
  final ApiAdapter _adapter;
  final bool _nativeCredentials;
  SessionStatus status = SessionStatus.loading;
  String? email;
  String? userUuidId;
  String? displayName;
  Future<SessionStatus>? _pending;
  int _epoch = 0;
  int get revision => _epoch;

  /// Canonical shared avatar endpoint strictly under `/user/avatar/v1/{user_uuid_id}`.
  Uri? get avatarUri {
    final uuid = userUuidId?.trim();
    if (uuid == null || uuid.isEmpty) return null;
    return app_settings.userAvatarUri(uuid);
  }

  Future<SessionStatus> refresh() {
    if (_pending != null) return _pending!;
    late final Future<SessionStatus> request;
    request = _read(_epoch).whenComplete(() {
      if (identical(_pending, request)) _pending = null;
    });
    return _pending = request;
  }

  Future<SessionStatus> _read(int epoch) async {
    await Future<void>.value();
    if (epoch != _epoch) return status;
    if (_nativeCredentials && !NativeAuthService.instance.signedIn) {
      clear();
      return status;
    }
    try {
      final response = await _adapter.get(
        Uri.parse('${app_settings.ASODYA_API_URL}/user/info/v1/'),
      );
      if (epoch != _epoch) return status;
      if (response.statusCode == 401 || response.statusCode == 403) {
        clear();
        if (!kIsWeb && NativeAuthService.instance.signedIn) {
          await NativeAuthService.instance.clear();
        }
        return status;
      }
      if (response.statusCode != 200) throw StateError('Session unavailable');
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final user = payload['data'] as Map<String, dynamic>;
      final address = user['email'];
      if (address is! String || address.trim().isEmpty) {
        throw const FormatException('Missing session identity');
      }
      final rawUuid = user['user_uuid_id'] ?? user['uuid_id'];
      final parsedUuid = rawUuid is String && rawUuid.trim().isNotEmpty
          ? rawUuid.trim()
          : null;
      final rawName = user['display_name'] ?? user['name'] ?? user['full_name'];
      final parsedName = rawName is String && rawName.trim().isNotEmpty
          ? rawName.trim()
          : null;
      if (email != null && email != address) _epoch++;
      email = address;
      userUuidId = parsedUuid;
      displayName = parsedName;
      status = SessionStatus.authenticated;
    } catch (_) {
      if (epoch != _epoch) return status;
      if (email != null) _epoch++;
      email = null;
      userUuidId = null;
      displayName = null;
      status = SessionStatus.unavailable;
    }
    notifyListeners();
    return status;
  }

  void clear() {
    _epoch++;
    _pending = null;
    email = null;
    userUuidId = null;
    displayName = null;
    status = SessionStatus.anonymous;
    notifyListeners();
  }
}
