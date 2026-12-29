import 'dart:io';

import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/services/pending_intent_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AS3.NATIVE.STATE.01 Certifications native route continuity', () {
    test('saves, restores, and clears last native route cleanly', () async {
      final tempDir = Directory.systemTemp.createTempSync('cert_state_test_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final store = PendingIntentStore(
        storage: LocalSourceAdapter(
          namespace: 'certifications.test.state_continuity',
          directory: tempDir,
        ),
      );
      expect(await store.readLastNativeRoute(), isNull);

      await store.saveLastNativeRoute('/v1/studies');
      expect(await store.readLastNativeRoute(), '/v1/studies');

      await store.saveLastNativeRoute('/v1/history?status=completed');
      expect(
        await store.readLastNativeRoute(),
        '/v1/history?status=completed',
      );

      // Unsafe / external paths must never be persisted.
      await store.saveLastNativeRoute('https://evil.example/x');
      expect(
        await store.readLastNativeRoute(),
        '/v1/history?status=completed',
      );

      await store.clearLastNativeRoute();
      expect(await store.readLastNativeRoute(), isNull);
    });
  });
}
