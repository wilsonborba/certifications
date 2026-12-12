import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/services/session_service.dart';

http.Response user(String email) => http.Response(
  jsonEncode({
    'data': {'email': email},
  }),
  200,
);
void main() {
  test('reads only the trusted gateway user-info identity', () async {
    final service = SessionService(
      adapter: ApiAdapter(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/user/info/v1/');
          return user('learner@example.test');
        }),
      ),
    );
    expect(await service.refresh(), SessionStatus.authenticated);
    expect(service.email, 'learner@example.test');
  });
  test(
    'logout fences a pending identity read and permits a new account read',
    () async {
      final old = Completer<http.Response>();
      final fresh = Completer<http.Response>();
      var calls = 0;
      final service = SessionService(
        adapter: ApiAdapter(
          client: MockClient((_) => calls++ == 0 ? old.future : fresh.future),
        ),
      );
      final first = service.refresh();
      await Future<void>.delayed(Duration.zero);
      service.clear();
      expect(service.email, isNull);
      expect(service.status, SessionStatus.anonymous);
      final second = service.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(calls, 2);
      old.complete(user('previous@example.test'));
      await first;
      expect(service.email, isNull);
      expect(service.status, SessionStatus.anonymous);
      fresh.complete(user('next@example.test'));
      await second;
      expect(service.email, 'next@example.test');
      expect(service.status, SessionStatus.authenticated);
    },
  );
  test('late previous failure cannot erase the new account', () async {
    final old = Completer<http.Response>();
    var calls = 0;
    final service = SessionService(
      adapter: ApiAdapter(
        client: MockClient(
          (_) => calls++ == 0
              ? old.future
              : Future.value(user('next@example.test')),
        ),
      ),
    );
    final first = service.refresh();
    await Future<void>.delayed(Duration.zero);
    service.clear();
    await service.refresh();
    old.complete(http.Response('', 503));
    await first;
    expect(service.email, 'next@example.test');
    expect(service.status, SessionStatus.authenticated);
  });
  test(
    'revoked session is anonymous; service failure is unavailable',
    () async {
      for (final code in [401, 403, 503]) {
        final service = SessionService(
          adapter: ApiAdapter(
            client: MockClient((_) async => http.Response('', code)),
          ),
        );
        expect(
          await service.refresh(),
          code == 503 ? SessionStatus.unavailable : SessionStatus.anonymous,
        );
        expect(service.email, isNull);
      }
    },
  );
  test('a response without a real email cannot invent identity', () async {
    final service = SessionService(
      adapter: ApiAdapter(
        client: MockClient(
          (_) async => http.Response('{"data":{"name":"Local user"}}', 200),
        ),
      ),
    );
    expect(await service.refresh(), SessionStatus.unavailable);
    expect(service.email, isNull);
  });
}
