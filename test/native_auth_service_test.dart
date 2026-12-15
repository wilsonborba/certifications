@TestOn('vm')
library;

import 'dart:convert';
import 'dart:async';
import 'package:certifications/core/utils/my_encryption.dart';
import 'package:certifications/dal/local/native_session_store.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemorySecureStore implements NativeSessionStore {
  String? value;
  bool failWrites = false;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String next) async {
    if (failWrites) throw StateError('Store locked');
    value = next;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}

class BlockingSessionStore extends MemorySecureStore {
  final started = Completer<void>();
  final resume = Completer<void>();
  @override
  Future<void> write(String next) async {
    if ((jsonDecode(next) as Map).containsKey('session_id')) {
      started.complete();
      await resume.future;
    }
    await super.write(next);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final entry in {
    TargetPlatform.macOS: 'macos',
    TargetPlatform.iOS: 'ios',
  }.entries) {
    test(
      'installed ${entry.value} handoff identifies the actual platform',
      () async {
        debugDefaultTargetPlatformOverride = entry.key;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final auth = NativeAuthService(store: MemorySecureStore());
        final uri = Uri.parse(await auth.loginUrl());
        final decoded =
            jsonDecode(
                  (await MyEncryption().decryptPayload(
                    uri.queryParameters['app_context']!,
                  ))!,
                )
                as Map;
        expect(decoded['platform'], entry.value);
        expect(decoded.containsKey('secret'), false);
      },
    );
  }
  test('handoff URL carries challenge but never the private secret', () async {
    final store = MemorySecureStore();
    final auth = NativeAuthService(store: store);
    final uri = Uri.parse(await auth.loginUrl());
    final context =
        jsonDecode(
              (await MyEncryption().decryptPayload(
                uri.queryParameters['app_context']!,
              ))!,
            )
            as Map;
    final saved = jsonDecode(store.value!) as Map;
    expect(context['handoff_id'], saved['handoff_id']);
    expect(context['challenge'], isNot(saved['secret']));
    expect(context.containsKey('secret'), false);
    expect(base64Url.decode('${context['challenge']}='), hasLength(32));
    expect(auth.matchCode, matches(RegExp('^[A-Z2-7]{4}\$')));
    final relaunched = NativeAuthService(store: store);
    await relaunched.initialize();
    expect(relaunched.pending, true);
    expect(relaunched.matchCode, auth.matchCode);
  });
  test(
    'completed session survives relaunch and is restricted to gateway origin',
    () async {
      final store = MemorySecureStore();
      final auth = NativeAuthService(store: store);
      await auth.loginUrl();
      final client = MockClient((request) async {
        expect(request.url.path, '/apps/api/v1/exchange');
        expect(jsonDecode(request.body)['app_id'], 'certifications');
        return http.Response(
          jsonEncode({
            'data': {'session_id': 'test-session', 'csrf_token': 'test-csrf'},
          }),
          200,
        );
      });
      expect(await auth.finish(client: client), true);
      final relaunched = NativeAuthService(store: store);
      await relaunched.initialize();
      expect(relaunched.signedIn, true);
      expect(
        relaunched.headers(
          Uri.parse('https://api.asodya.com/apps/certifications/v1/studies'),
        )['cookie'],
        contains('test-session'),
      );
      expect(
        relaunched.headers(Uri.parse('https://untrusted.example/file')),
        isEmpty,
      );
      expect(relaunched.headers(Uri.parse('http://api.asodya.com/')), isEmpty);
      await relaunched.clear();
      expect(store.value, null);
      expect(relaunched.signedIn, false);
    },
  );
  test(
    'failed pending persistence stays signed out and allows a fresh retry',
    () async {
      final store = MemorySecureStore()..failWrites = true;
      final auth = NativeAuthService(store: store);
      await expectLater(auth.loginUrl(), throwsStateError);
      expect(auth.pending, false);
      expect(auth.matchCode, isEmpty);
      expect(store.value, isNull);
      store.failWrites = false;
      await auth.loginUrl();
      expect(auth.pending, true);
    },
  );
  test('unfinished login keeps pending request for manual Finish', () async {
    final auth = NativeAuthService(store: MemorySecureStore());
    await auth.loginUrl();
    expect(
      await auth.finish(
        client: MockClient(
          (_) async =>
              http.Response('{"data":{"code":"HANDOFF_NOT_FINISHED"}}', 409),
        ),
      ),
      false,
    );
    expect(auth.pending, true);
    expect(auth.signedIn, false);
  });
  test('secure store failure never enables an unpersisted session', () async {
    final store = MemorySecureStore();
    final auth = NativeAuthService(store: store);
    await auth.loginUrl();
    store.failWrites = true;
    await expectLater(
      auth.finish(
        client: MockClient(
          (_) async => http.Response(
            '{"data":{"session_id":"test","csrf_token":"csrf"}}',
            200,
          ),
        ),
      ),
      throwsStateError,
    );
    expect(auth.signedIn, false);
  });
  test('logout cancels a late login response', () async {
    final auth = NativeAuthService(store: MemorySecureStore());
    await auth.loginUrl();
    final result = await auth.finish(
      client: MockClient((_) async {
        await auth.clear();
        return http.Response(
          '{"data":{"session_id":"test","csrf_token":"csrf"}}',
          200,
        );
      }),
    );
    expect(result, false);
    expect(auth.signedIn, false);
  });
  test(
    'logout and replacement handoff cannot be erased by a late secure write',
    () async {
      final store = BlockingSessionStore();
      final auth = NativeAuthService(store: store);
      await auth.loginUrl();
      final finishing = auth.finish(
        client: MockClient(
          (_) async => http.Response(
            '{"data":{"session_id":"old","csrf_token":"old-csrf"}}',
            200,
          ),
        ),
      );
      await store.started.future;
      final clearing = auth.clear();
      final replacement = auth.loginUrl();
      store.resume.complete();
      expect(await finishing, false);
      await clearing;
      await replacement;
      expect(auth.signedIn, false);
      expect(auth.pending, true);
      expect((jsonDecode(store.value!) as Map)['type'], 'pending');
    },
  );
}
