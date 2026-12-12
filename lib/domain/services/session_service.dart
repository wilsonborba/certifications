import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/dal/remote/api_adapter.dart';

enum SessionStatus { loading, authenticated, anonymous, unavailable }

/// Identity comes from the gateway's validated session, never a local flag.
class SessionService extends ChangeNotifier {
  SessionService({ApiAdapter? adapter}) : _adapter = adapter ?? ApiAdapter();
  static final instance = SessionService();
  final ApiAdapter _adapter;
  SessionStatus status = SessionStatus.loading;
  String? email;
  Future<SessionStatus>? _pending;

  Future<SessionStatus> refresh() => _pending ??= _read().whenComplete(() {
    _pending = null;
  });

  Future<SessionStatus> _read() async {
    try {
      final response = await _adapter.get(
        Uri.parse('${app_settings.ASODYA_API_URL}/user/info/v1/'),
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        clear();
        return status;
      }
      if (response.statusCode != 200) throw StateError('Session unavailable');
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final user = payload['data'] as Map<String, dynamic>;
      final address = user['email'];
      if (address is! String || address.trim().isEmpty) {
        throw const FormatException('Missing session identity');
      }
      email = address;
      status = SessionStatus.authenticated;
    } catch (_) {
      email = null;
      status = SessionStatus.unavailable;
    }
    notifyListeners();
    return status;
  }

  void clear() {
    email = null;
    status = SessionStatus.anonymous;
    notifyListeners();
  }
}
