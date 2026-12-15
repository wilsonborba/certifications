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
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryPreferences extends LocalSourceAdapter {
  _MemoryPreferences() : super(namespace: 'apple-ci-only');
  @override
  Future<T?> read<T>(String key) async => null;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const expected = '/v1/studies/00000000-0000-4000-8000-000000000079';
  final observed = ValueNotifier<bool>(false);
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
                      : 'QA ANONYMOUS SESSION FIXTURE\nAwaiting an actual OS study link',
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
