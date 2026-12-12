import 'dart:convert';
import 'dart:async';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/services/certificate_verification_api_service.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/certificates/certificate_issue_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> issued() => {
  'id': 'certificate-id',
  'verification_code': 'QA-CODE',
  'holder_public_id': 'public-holder',
  'holder_name': 'Ana Silva',
  'quiz_id': 'quiz-own',
  'quiz_title': 'Polygon fixture',
  'attempt_id': 'attempt-own',
  'score_correct': 0,
  'score_total': 1,
  'status': 'active',
  'revocation_reason': '',
  'issued_at': 1760000000,
  'revoked_at': null,
  'pdf_url': '/certificates/QA-CODE/files/pdf',
  'image_url': '/certificates/QA-CODE/files/image',
};
Widget app(CertificateVerificationApiService service) => MaterialApp(
  navigatorKey: NavigationService.navigatorKey,
  locale: const Locale('en'),
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  onGenerateRoute: (s) => MaterialPageRoute(
    settings: s,
    builder: (_) => Scaffold(body: Text('Destination ${s.name}')),
  ),
  home: Scaffold(
    body: ListView(
      children: [
        CertificateIssueCard(attemptId: 'attempt-own', service: service),
      ],
    ),
  ),
);
CertificateVerificationApiService service(
  Future<http.Response> Function(http.Request) handle, {
  Future<http.Response> Function(http.Request)? lookup,
}) => CertificateVerificationApiService(
  adapter: ApiAdapter(
    client: MockClient((r) {
      if (r.method == 'GET' && r.url.path.endsWith('/certificate')) {
        return lookup?.call(r) ??
            Future.value(
              http.Response(
                '{"error":"certificate_not_found","message":"No certificate"}',
                404,
              ),
            );
      }
      return handle(r);
    }),
    csrfTokenProvider: () => null,
  ),
);
Future<void> request(WidgetTester t) async {
  await t.tap(find.widgetWithText(FilledButton, 'Request certificate'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'mount never mutates and explicit eligibility precedes holder identity',
    (t) async {
      final requests = <http.Request>[];
      var confirmed = false;
      final api = service((r) async {
        requests.add(r);
        if (r.method == 'GET') {
          return http.Response(
            jsonEncode({
              'holder_id': null,
              'display_name': null,
              'confirmed': false,
            }),
            200,
          );
        }
        if (r.method == 'PUT') {
          confirmed = true;
          return http.Response(
            jsonEncode({
              'holder_id': 'holder-own',
              'display_name': 'Ana Silva',
              'confirmed': true,
            }),
            200,
          );
        }
        if (!confirmed) {
          return http.Response(
            '{"error":"identity_not_confirmed","message":"Confirm holder identity"}',
            422,
          );
        }
        return http.Response(jsonEncode(issued()), 200);
      });
      await t.pumpWidget(app(api));
      await t.pumpAndSettle();
      expect(requests, isEmpty);
      expect(find.byType(TextField), findsNothing);
      await request(t);
      expect(requests.map((r) => r.method), ['POST', 'GET']);
      expect(find.byType(TextField), findsOneWidget);
      await t.enterText(find.byType(TextField), ' Ana   Silva ');
      await t.pump();
      await t.tap(find.text('Preview and confirm name'));
      await t.pumpAndSettle();
      expect(find.text('Ana Silva'), findsNWidgets(2));
      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await t.pumpAndSettle();
      expect(requests.map((r) => r.method), ['POST', 'GET', 'PUT']);
      expect(jsonDecode(requests.last.body), {'display_name': 'Ana Silva'});
      expect(find.textContaining('QA-CODE'), findsNothing);
      await request(t);
      expect(requests.map((r) => r.method), ['POST', 'GET', 'PUT', 'POST']);
      expect(find.textContaining('QA-CODE'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    },
  );
  for (final item in [
    (
      403,
      'answer_knowledge_practice_only',
      'This attempt is practice-only because answers were known before completion. It cannot issue a certificate.',
    ),
    (
      422,
      'private_quiz',
      'Certificates are not available for private quizzes.',
    ),
    (
      403,
      'creator_practice_only',
      'This creator practice attempt cannot issue a certificate.',
    ),
    (
      422,
      'attempt_not_completed',
      'Complete this attempt before requesting a certificate.',
    ),
  ]) {
    testWidgets('${item.$2} denial never asks for a permanent holder name', (
      t,
    ) async {
      final requests = <http.Request>[];
      final api = service((r) async {
        requests.add(r);
        return http.Response(
          jsonEncode({'error': item.$2, 'message': 'Fixture denial'}),
          item.$1,
        );
      });
      await t.pumpWidget(app(api));
      await t.pumpAndSettle();
      await request(t);
      expect(requests, hasLength(1));
      expect(requests.single.method, 'POST');
      expect(find.text(item.$3), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.text('Retry certificate issue'), findsNothing);
    });
  }
  testWidgets('canceling exact name confirmation performs no identity mutation', (
    t,
  ) async {
    final requests = <http.Request>[];
    final api = service((r) async {
      requests.add(r);
      return r.method == 'POST'
          ? http.Response(
              '{"error":"identity_not_confirmed","message":"Confirm identity"}',
              422,
            )
          : http.Response(
              '{"holder_id":null,"display_name":null,"confirmed":false}',
              200,
            );
    });
    await t.pumpWidget(app(api));
    await t.pumpAndSettle();
    await request(t);
    await t.enterText(find.byType(TextField), 'Ana Silva');
    await t.pump();
    await t.tap(find.text('Preview and confirm name'));
    await t.pumpAndSettle();
    await t.tap(find.text('Close'));
    await t.pumpAndSettle();
    expect(requests.map((r) => r.method), ['POST', 'GET']);
    expect(find.textContaining('QA-CODE'), findsNothing);
  });
  testWidgets(
    'temporary error retries the exact saved attempt without a score threshold',
    (t) async {
      final requests = <http.Request>[];
      final api = service((r) async {
        requests.add(r);
        return requests.length == 1
            ? http.Response(
                '{"error":"service_unavailable","message":"Unavailable"}',
                503,
              )
            : http.Response(jsonEncode(issued()), 200);
      });
      await t.pumpWidget(app(api));
      await t.pumpAndSettle();
      await request(t);
      await t.tap(find.widgetWithText(FilledButton, 'Retry certificate issue'));
      await t.pumpAndSettle();
      expect(
        requests.map((r) => r.url.path),
        everyElement(
          '/apps/certifications/v1/attempts/attempt-own/certificate',
        ),
      );
      expect(requests.map((r) => r.method), everyElement('POST'));
      expect(find.textContaining('QA-CODE'), findsOneWidget);
    },
  );
  testWidgets(
    '401 offers ordinary sign in while 403 preserves authenticated identity',
    (t) async {
      for (final status in [401, 403]) {
        await t.pumpWidget(const SizedBox.shrink());
        SessionService.instance.status = SessionStatus.authenticated;
        await t.pumpWidget(
          app(
            service(
              (_) async => http.Response(
                '{"error":"access_denied","message":"Denied"}',
                status,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await request(t);
        expect(SessionService.instance.status, SessionStatus.authenticated);
        expect(find.byType(TextField), findsNothing);
        if (status == 401) {
          await t.tap(find.text('Log in'));
          await t.pumpAndSettle();
          expect(SessionService.instance.status, SessionStatus.anonymous);
          expect(
            find.text('Destination /v1/attempts/attempt-own/results'),
            findsOneWidget,
          );
        } else {
          expect(
            find.text('You cannot request a certificate for this attempt.'),
            findsOneWidget,
          );
          expect(find.text('Log in'), findsNothing);
        }
      }
    },
  );
  testWidgets(
    'saved certificate is read by attempt on each fresh mount without issuance',
    (t) async {
      final reads = <http.Request>[];
      final mutations = <http.Request>[];
      final api = service(
        (r) async {
          mutations.add(r);
          throw StateError('No mutation expected');
        },
        lookup: (r) async {
          reads.add(r);
          return http.Response(jsonEncode(issued()), 200);
        },
      );
      for (var mount = 0; mount < 2; mount++) {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpWidget(app(api));
        await t.pumpAndSettle();
        expect(find.textContaining('QA-CODE'), findsOneWidget);
        expect(find.text('Ana Silva'), findsOneWidget);
        expect(find.byType(FilledButton), findsNothing);
        expect(find.text('Open verification and downloads'), findsOneWidget);
      }
      expect(reads, hasLength(2));
      expect(reads.map((r) => r.method), everyElement('GET'));
      expect(
        reads.map((r) => r.url.path),
        everyElement(
          '/apps/certifications/v1/attempts/attempt-own/certificate',
        ),
      );
      expect(mutations, isEmpty);
      await t.tap(find.text('Open verification and downloads'));
      await t.pumpAndSettle();
      expect(find.text('Destination /v1/certificates/QA-CODE'), findsOneWidget);
    },
  );
  testWidgets(
    'revoked persisted certificate retains code and honest status without request',
    (t) async {
      final record = issued()
        ..addAll({
          'status': 'revoked',
          'revocation_reason': 'Fixture revocation',
          'revoked_at': 1760000090,
        });
      await t.pumpWidget(
        app(
          service(
            (_) async => throw StateError('No mutation'),
            lookup: (_) async => http.Response(jsonEncode(record), 200),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Revoked'), findsOneWidget);
      expect(find.text('Fixture revocation'), findsOneWidget);
      expect(find.textContaining('QA-CODE'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    },
  );
  testWidgets(
    'loading and failed lookup never imply absence; retry performs GET only',
    (t) async {
      final pending = Completer<http.Response>();
      var reads = 0, mutations = 0;
      final api = service(
        (_) async {
          mutations++;
          throw StateError('No mutation');
        },
        lookup: (_) {
          reads++;
          return reads == 1
              ? pending.future
              : Future.value(
                  http.Response(
                    '{"error":"certificate_not_found","message":"Absent"}',
                    404,
                  ),
                );
        },
      );
      await t.pumpWidget(app(api));
      await t.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      pending.complete(
        http.Response('{"error":"unavailable","message":"Try later"}', 503),
      );
      await t.pumpAndSettle();
      expect(find.byType(FilledButton), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(reads, 2);
      expect(mutations, 0);
      expect(
        find.widgetWithText(FilledButton, 'Request certificate'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'missing attempt and access errors do not enable certificate issuance',
    (t) async {
      for (final status in [401, 403, 404]) {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpWidget(
          app(
            service(
              (_) async => throw StateError('No mutation'),
              lookup: (_) async => http.Response(
                '{"error":"not_found","message":"Unavailable"}',
                status,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(FilledButton), findsNothing);
        expect(
          find.text('Log in'),
          status == 401 ? findsOneWidget : findsNothing,
        );
      }
    },
  );
  testWidgets('certificate for a different attempt fails closed', (t) async {
    final record = issued()..['attempt_id'] = 'different-attempt';
    await t.pumpWidget(
      app(
        service(
          (_) async => throw StateError('No mutation'),
          lookup: (_) async => http.Response(jsonEncode(record), 200),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('QA-CODE'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });
}
