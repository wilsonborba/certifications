import 'package:certifications/core/routes.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/services/pending_intent_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('redeemed gateway target resumes the owner-authorized study route', () {
    final route = CertificationsRoute.parse(
      Uri.parse('https://certifications.example/studies/prepared-study-123'),
    );
    expect(route.screen, CertificationsScreen.studyDetail);
    expect(route.id, 'prepared-study-123');
    expect(route.requiresAuth, isTrue);
    expect(route.routeTemplate, '/v1/studies/:study_id');
    expect(
      CertificationsRoute.parse(Uri.parse('/studies/invalid%2Fstudy')).screen,
      CertificationsScreen.notFound,
    );
  });

  final storage = LocalSourceAdapter(
    namespace: 'certifications.pending_intent',
  );
  final intents = PendingIntentStore.instance;

  setUp(() async {
    await storage.delete('prepared_study');
  });

  test(
    'prepared source identifier survives login and is consumed once',
    () async {
      await intents.savePreparedStudyIntent('prepared-study-123');
      expect(await intents.consumePreparedStudyIntent(), 'prepared-study-123');
      expect(await intents.consumePreparedStudyIntent(), isNull);
    },
  );

  test('expired and malformed handoffs do not resume', () async {
    for (final value in [
      {'id': 'valid-study', 'expires_at': 0},
      {'id': 'https://untrusted.example', 'expires_at': 9999999999999},
      {'id': 42, 'expires_at': 9999999999999},
    ]) {
      await storage.upsert('prepared_study', value);
      expect(await intents.consumePreparedStudyIntent(), isNull);
      expect(await storage.read('prepared_study'), isNull);
    }
    await intents.savePreparedStudyIntent('../private');
    expect(await intents.consumePreparedStudyIntent(), isNull);
  });

  test(
    'handoff stores only its identifier and expiry, without source data',
    () async {
      await intents.savePreparedStudyIntent('safe-study');
      final raw = await storage.read<Map<String, dynamic>>('prepared_study');
      expect(raw!.keys.toSet(), {'id', 'expires_at'});
    },
  );
}
