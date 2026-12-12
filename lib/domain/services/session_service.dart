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
  Future<SessionStatus>? _pending;
  int _epoch = 0;
  int get revision => _epoch;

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
      if (email != null && email != address) _epoch++;
      email = address;
      status = SessionStatus.authenticated;
    } catch (_) {
      if (epoch != _epoch) return status;
      if (email != null) _epoch++;
      email = null;
      status = SessionStatus.unavailable;
    }
    notifyListeners();
    return status;
  }

  void clear() {
    _epoch++;
    _pending = null;
    email = null;
    status = SessionStatus.anonymous;
    notifyListeners();
  }
}
