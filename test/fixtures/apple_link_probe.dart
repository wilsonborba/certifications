// CI-only entry point. It uses the real App and OS MethodChannel, with an
// anonymous HTTP double. No production account, secret or study is used.
import 'dart:async';
import 'package:certifications/app.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/services/client_telemetry_service.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:certifications/dal/local/native_session_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryPreferences extends LocalSourceAdapter {
  _MemoryPreferences() : super(namespace: 'apple-ci-only');
  @override
  Future<T?> read<T>(String key) async => null;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // This test-only entry exposes actual rendered labels to native XCTest.
  WidgetsBinding.instance.ensureSemantics();
  const expected = '/v1/studies/00000000-0000-4000-8000-000000000079';
  final observed = ValueNotifier<bool>(false);
  final secureStorageVerified = ValueNotifier<bool>(false);
  unawaited(_verifyPrivateKeychain(secureStorageVerified));
  final session = SessionService(
    adapter: ApiAdapter(
      client: MockClient((request) async {
        if (request.method != 'GET' || request.url.path != '/user/info/v1/') {
          throw StateError('Unexpected QA request');
        }
        return http.Response('', 401);
      }),
    ),
  );
  ClientTelemetryService.instance.attachClientForTest(
    MockClient((_) async => http.Response('{}', 200)),
  );
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          App(
            initialRoute: '/v1/dashboard',
            sessionService: session,
            preferences: AppPreferences(storage: _MemoryPreferences()),
          ),
          Positioned(
            bottom: 30,
            left: 12,
            right: 12,
            child: ValueListenableBuilder<bool>(
              valueListenable: secureStorageVerified,
              builder: (_, verified, _) => ColoredBox(
                color: verified ? Colors.green : Colors.black,
                child: Text(
                  verified
                      ? 'QA KEYCHAIN ROUNDTRIP VERIFIED'
                      : 'QA KEYCHAIN NOT VERIFIED',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ),
          ),
          Positioned(
            top: 55,
            left: 12,
            right: 12,
            child: ValueListenableBuilder<bool>(
              valueListenable: observed,
              builder: (_, verified, _) => ColoredBox(
                color: verified ? Colors.green : Colors.black,
                child: Text(
                  verified
                      ? 'QA STUDY ROUTE VERIFIED\n$expected'
                      : 'QA ANONYMOUS SESSION FIXTURE\nOS secure-storage smoke check',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  var checks = 0;
  Timer.periodic(const Duration(milliseconds: 250), (timer) {
    var verified = false;
    void inspect(Element element) {
      final widget = element.widget;
      if (widget is SessionGate && widget.requestedPath == expected) {
        verified = true;
      }
      element.visitChildren(inspect);
    }

    final root = WidgetsBinding.instance.rootElement;
    if (root != null) inspect(root);
    observed.value = verified;
    if (++checks >= 240) timer.cancel();
  });
}

Future<void> _verifyPrivateKeychain(ValueNotifier<bool> verified) async {
  const storage = FlutterSecureStorage(
    mOptions: SecureNativeSessionStore.macOsOptions,
  );
  const key = 'certifications.apple_ci_roundtrip';
  const value = 'synthetic CI storage fixture, not authentication data';
  try {
    await storage
        .write(key: key, value: value)
        .timeout(const Duration(seconds: 10));
    final result = await storage
        .read(key: key)
        .timeout(const Duration(seconds: 10));
    await storage.delete(key: key).timeout(const Duration(seconds: 10));
    final absent = await storage
        .read(key: key)
        .timeout(const Duration(seconds: 10));
    verified.value = result == value && absent == null;
  } catch (_) {
    verified.value = false;
  }
}
