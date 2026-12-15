@TestOn('vm')
library;

import 'package:certifications/dal/local/native_session_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final calls = <MethodCall>[];
  String? primary;
  String? legacy;
  int? legacyError;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    calls.clear();
    primary = null;
    legacy = null;
    legacyError = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final options = (call.arguments as Map)['options'] as Map;
          final old = options['usesDataProtectionKeychain'] == 'true';
          if (old && legacyError != null) {
            throw PlatformException(
              code: 'Unexpected security result code',
              details: legacyError,
            );
          }
          if (call.method == 'read') return old ? legacy : primary;
          if (call.method == 'write') {
            primary = (call.arguments as Map)['value'] as String;
            return null;
          }
          if (call.method == 'delete') {
            if (old) {
              legacy = null;
            } else {
              primary = null;
            }
            return null;
          }
          throw StateError('Unexpected storage method');
        });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test(
    'macOS writes use the login Keychain without a provisioned access group',
    () async {
      final store = SecureNativeSessionStore();
      await store.write('synthetic fixture');
      expect(await store.read(), 'synthetic fixture');
      final options = (calls.first.arguments as Map)['options'] as Map;
      expect(options['usesDataProtectionKeychain'], 'false');
      expect(options['accessibility'], isNull);
      expect(options['groupId'], isNull);
      expect(options['synchronizable'], 'false');
    },
  );
  test(
    'readable entitled legacy data migrates, logout cannot resurrect it',
    () async {
      legacy = 'synthetic old session';
      final store = SecureNativeSessionStore();
      expect(await store.read(), legacy);
      expect(primary, legacy);
      legacyError = -34018;
      await store.delete();
      expect(primary, '');
      final before = calls.length;
      expect(await store.read(), isNull);
      expect(calls.length, before + 1);
    },
  );
  test('only missing legacy entitlement is ignored', () async {
    legacyError = -34018;
    expect(await SecureNativeSessionStore().read(), isNull);
    legacyError = -25293;
    await expectLater(
      SecureNativeSessionStore().read(),
      throwsA(isA<PlatformException>()),
    );
  });
  test('iOS keeps its original storage and delete behavior', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final store = SecureNativeSessionStore();
    await store.write('synthetic iOS fixture');
    await store.delete();
    expect(calls.last.method, 'delete');
    expect(
      (calls.first.arguments as Map)['options'],
      isNot(contains('usesDataProtectionKeychain')),
    );
  });
}
