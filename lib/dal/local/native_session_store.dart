import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class NativeSessionStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureNativeSessionStore implements NativeSessionStore {
  static const _storage = FlutterSecureStorage();
  static const _key = 'certifications.installed_session.v1';
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> delete() => _storage.delete(key: _key);
}
