import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class NativeSessionStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureNativeSessionStore implements NativeSessionStore {
  // The classic login Keychain supports ordinary desktop distribution without
  // a provisioned data-protection access group. Other platforms keep defaults.
  static const macOsOptions = MacOsOptions(
    usesDataProtectionKeychain: false,
    accessibility: null,
    synchronizable: false,
  );
  static const _storage = FlutterSecureStorage(mOptions: macOsOptions);
  static const _legacyStorage = FlutterSecureStorage();
  static const _key = 'certifications.installed_session.v1';
  bool get _isMac => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  bool _missingLegacyEntitlement(PlatformException error) =>
      error.details == -34018 || error.code == '-34018';

  @override
  Future<String?> read() async {
    final value = await _storage.read(key: _key);
    // An empty primary record is an intentional logout tombstone, not a reason
    // to restore a credential from a previously entitled application build.
    if (value != null) return value.isEmpty ? null : value;
    if (!_isMac) return null;
    String? legacy;
    try {
      legacy = await _legacyStorage.read(key: _key);
    } on PlatformException catch (error) {
      if (!_missingLegacyEntitlement(error)) rethrow;
    }
    if (legacy == null || legacy.isEmpty) return null;
    await write(legacy);
    return legacy;
  }

  @override
  Future<void> write(String value) async {
    try {
      await _storage.write(key: _key, value: value);
    } on PlatformException catch (error) {
      if (_isMac) {
        final status = error.details;
        debugPrint(
          'Certifications macOS Keychain write failed; status=${status is int ? status : "unknown"}',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> delete() async {
    if (!_isMac) {
      await _storage.delete(key: _key);
      return;
    }
    await write('');
    try {
      await _legacyStorage.delete(key: _key);
    } on PlatformException catch (error) {
      if (!_missingLegacyEntitlement(error)) rethrow;
    }
  }
}
