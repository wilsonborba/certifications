@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/models/attempt_review.dart';
import 'package:certifications/domain/models/study_history.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/services/study_history_api_service.dart';
import 'package:certifications/domain/services/certificate_collection_api_service.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/presentation/widgets/attempt_review_screens.dart';
import 'package:certifications/presentation/widgets/study_dashboard/on_study_dashboard.dart';
import 'package:certifications/presentation/widgets/certificates/on_certificates.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'design_system_test.dart' show loadFonts;

const overview = AttemptOverview(
  createdQuizCount: 3,
  completedAttemptCount: 2,
  distinctQuizzesAttempted: 1,
  allAttemptMeanScorePct: 75,
  allAttemptScoreDenominator: 2,
  latestAttemptPerQuizMeanScorePct: 100,
  latestAttemptPerQuizScoreDenominator: 1,
  averageCompletionTimeSeconds: 60,
  completionTimeDenominator: 2,
  questionProvenance: {},
);
const row = AttemptHistoryItem(
  id: 'own-attempt',
  quizId: 'polygon-quiz',
  quizTitle: 'Polygon assessment',
  quizOrigin: 'creator',
  quizVersionId: 'v1',
  status: 'in_progress',
  startedAt: 1760000000,
);

class Attempts extends AttemptReviewApiService {
  Object? error;
  bool empty = false;
  bool noScores = false;
  Completer<AttemptHistoryPage>? gate;
  final queries = <AttemptHistoryQuery>[];
  @override
  Future<AttemptOverview> getOverview() async {
    if (error != null) throw error!;
    return noScores
        ? const AttemptOverview(
            createdQuizCount: 0,
            completedAttemptCount: 0,
            distinctQuizzesAttempted: 0,
            allAttemptMeanScorePct: null,
            allAttemptScoreDenominator: 0,
            latestAttemptPerQuizMeanScorePct: null,
            latestAttemptPerQuizScoreDenominator: 0,
            averageCompletionTimeSeconds: null,
            completionTimeDenominator: 0,
            questionProvenance: {},
          )
        : overview;
  }

  @override
  Future<AttemptHistoryPage> listAttempts(AttemptHistoryQuery q) async {
    queries.add(q);
    if (error != null) throw error!;
    if (gate != null) return gate!.future;
    return AttemptHistoryPage(
      items: empty ? [] : [row],
      total: empty ? 0 : 21,
      limit: q.limit,
      offset: q.offset,
    );
  }
}

class Studies extends StudyHistoryApiService {
  String? intent = 'authoring';
  String? lifecycle;
  String jobStatus = 'running';
  Object? error;
  bool empty = false;
  final queries = <StudyHistoryQuery>[];
  @override
  Future<StudyHistoryPage> list(StudyHistoryQuery q) async {
    queries.add(q);
    if (error != null) throw error!;
    return StudyHistoryPage.fromJson({
      'items': empty
          ? []
          : [
              {
                'id': 'own-study',
                'title': 'Polygon source material',
                'status': 'active',
                'quiz_id': 'polygon-quiz',
                'created_at': 1760000000,
                'launch_intent': intent,
                'quiz_lifecycle':
                    lifecycle ?? (intent == 'authoring' ? 'draft' : 'active'),
                'can_edit':
                    (lifecycle ??
                        (intent == 'authoring' ? 'draft' : 'active')) ==
                    'draft',
                'can_finalize':
                    (lifecycle ??
                        (intent == 'authoring' ? 'draft' : 'active')) ==
                    'draft',
                'quiz_version_id': 'v1',
                'latest_generation': {
                  'id': 'job-own',
                  'study_id': 'own-study',
                  'quiz_id': 'polygon-quiz',
                  'status': jobStatus,
                  'language': 'en',
                  'requested_count': 1,
                  'queue_position': 0,
                  'saved_count': 0,
                  'stop_requested': false,
                  'error_code': '',
                  'queued_at': 1760000000,
                },
              },
            ],
      'total': empty ? 0 : 21,
      'limit': q.limit,
      'offset': q.offset,
      'available_tags': [],
    });
  }
}

Map<String, dynamic> certJson(String status) => {
  'id': 'own-cert',
  'verification_code': 'QA-POLYGON',
  'holder_public_id': 'public-holder',
  'holder_name': 'Example QA Learner',
  'quiz_id': 'polygon-quiz',
  'quiz_title': 'Polygon assessment',
  'attempt_id': 'own-attempt',
  'score_correct': 1,
  'score_total': 1,
  'status': status,
  'revocation_reason': status == 'revoked' ? 'Fixture revoked' : '',
  'issued_at': 1760000000,
  'revoked_at': status == 'revoked' ? 1760000001 : null,
  'pdf_url': '/certificates/QA-POLYGON/files/pdf',
  'image_url': '/certificates/QA-POLYGON/files/image',
};

class Certificates extends CertificateCollectionApiService {
  Object? error;
  bool empty = false;
  final requests = <int>[];
  @override
  Future<CertificateCollectionPage> list({
    int limit = 20,
    int offset = 0,
  }) async {
    requests.add(offset);
    if (error != null) throw error!;
    return CertificateCollectionPage.fromJson({
      'items': empty ? [] : [certJson('active'), certJson('revoked')],
      'total': empty ? 0 : 22,
      'limit': limit,
      'offset': offset,
    });
  }
}

Widget app(
  Widget child, {
  String locale = 'en',
  bool dark = false,
  double scale = 1,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  navigatorKey: NavigationService.navigatorKey,
  theme: AppTheme.light(),
  darkTheme: AppTheme.dark(),
  themeMode: dark ? ThemeMode.dark : ThemeMode.light,
  locale: Locale(locale),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackCupertinoLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  builder: (c, w) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
    child: w!,
  ),
  onGenerateRoute: (settings) => MaterialPageRoute(
    settings: settings,
    builder: (_) => Scaffold(body: Text('Destination ${settings.name}')),
  ),
  home: Scaffold(body: child),
);
Future<void> open(
  WidgetTester t,
  Widget child, {
  double width = 1100,
  String locale = 'en',
  bool dark = false,
  double scale = 1,
}) async {
  await t.pumpWidget(const SizedBox.shrink());
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 1100);
  await t.pumpWidget(app(child, locale: locale, dark: dark, scale: scale));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'active quiz or pending attempt outranks failed and cancelled generation history',
    (t) async {
      addTearDown(t.view.reset);
      for (final status in ['failed', 'cancelled']) {
        for (final pending in [false, true]) {
          await open(
            t,
            OnStudyDashboardScreen(
              historyApi: Studies()
                ..lifecycle = 'active'
                ..jobStatus = status,
              attemptApi: Attempts()..empty = !pending,
            ),
          );
          final button = find.widgetWithText(
            FilledButton,
            pending ? 'Resume attempt' : 'Open assessment',
          );
          await t.ensureVisible(button);
          await t.pumpAndSettle();
          await t.tap(button);
          await t.pumpAndSettle();
          expect(
            find.text(
              pending
                  ? 'Destination /v1/attempts/own-attempt'
                  : 'Destination /v1/quizzes/polygon-quiz?take=true',
            ),
            findsOneWidget,
          );
          await t.pumpWidget(const SizedBox());
        }
      }
    },
  );

  setUpAll(() async {
    await loadFonts();
    await initializeDateFormatting();
  });
  tearDown(() {});
  test(
    'owner certificate collection uses GET and bounded page query only',
    () async {
      final seen = <http.Request>[];
      final service = CertificateCollectionApiService(
        adapter: ApiAdapter(
          client: MockClient((r) async {
            seen.add(r);
            return http.Response(
              jsonEncode({
                'items': [certJson('active')],
                'total': 1,
                'limit': 20,
                'offset': 0,
              }),
              200,
            );
          }),
          csrfTokenProvider: () => null,
        ),
      );
      final page = await service.list();
      expect(page.items.single.verificationCode, 'QA-POLYGON');
      expect(seen.single.method, 'GET');
      expect(seen.single.url.path, '/apps/certifications/v1/me/certificates');
      expect(seen.single.url.queryParameters, {'limit': '20', 'offset': '0'});
    },
  );
  testWidgets(
    'study management is first and pending attempts use authoritative owner query',
    (t) async {
      addTearDown(t.view.reset);
      final studies = Studies();
      final attempts = Attempts();
      await open(
        t,
        OnStudyDashboardScreen(historyApi: studies, attemptApi: attempts),
      );
      expect(find.text('Completed Metrics'), findsNothing);
      expect(find.text('Your Certificates'), findsNothing);
      expect(find.text('Polygon source material'), findsOneWidget);
      expect(find.text('Create quiz'), findsOneWidget);
      expect(find.text('Author questions'), findsNothing);
      expect(attempts.queries.single.status, AttemptHistoryStatus.inProgress);
      expect(attempts.queries.single.limit, 5);
      await t.ensureVisible(find.text('Generation progress'));
      await t.tap(find.text('Generation progress'));
      await t.pumpAndSettle();
      expect(find.text('Destination /v1/generations/job-own'), findsOneWidget);
    },
  );
  testWidgets(
    'study continuation keeps assessment authoring and failed jobs distinct',
    (t) async {
      addTearDown(t.view.reset);
      for (final sample in [
        (
          null,
          false,
          'completed',
          'Open assessment',
          '/v1/quizzes/polygon-quiz?take=true',
        ),
        (null, true, 'completed', 'Resume attempt', '/v1/attempts/own-attempt'),
        (
          'assessment',
          true,
          'completed',
          'Resume attempt',
          '/v1/attempts/own-attempt',
        ),
        (
          'assessment',
          false,
          'completed',
          'Open assessment',
          '/v1/quizzes/polygon-quiz?take=true',
        ),
        (
          'authoring',
          false,
          'completed',
          'Continue draft',
          '/v1/studies/own-study/questions',
        ),
        (
          'assessment',
          false,
          'failed',
          'Open assessment',
          '/v1/quizzes/polygon-quiz?take=true',
        ),
      ]) {
        await open(
          t,
          OnStudyDashboardScreen(
            historyApi: Studies()
              ..intent = sample.$1
              ..jobStatus = sample.$3,
            attemptApi: Attempts()..empty = !sample.$2,
          ),
        );
        final action = find.widgetWithText(FilledButton, sample.$4);
        await t.ensureVisible(action);
        await t.tap(action);
        await t.pumpAndSettle();
        expect(find.text('Destination ${sample.$5}'), findsOneWidget);
      }
    },
  );

  testWidgets(
    'history has bounded pagination, explicit resume and desktop table',
    (t) async {
      addTearDown(t.view.reset);
      final a = Attempts();
      await open(t, AttemptHistoryScreen(api: a));
      expect(find.byType(DataTable), findsOneWidget);
      await t.ensureVisible(find.text('Next page'));
      await t.tap(find.text('Next page'));
      await t.pumpAndSettle();
      expect(a.queries.last.offset, 20);
      await t.ensureVisible(find.byType(TextField).first);
      await t.enterText(find.byType(TextField).first, 'polygon');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(a.queries.last.offset, 0);
      expect(a.queries.last.q, 'polygon');
      await t.ensureVisible(find.text('Resume attempt'));
      await t.tap(find.text('Resume attempt'));
      await t.pumpAndSettle();
      expect(find.text('Destination /v1/attempts/own-attempt'), findsOneWidget);
    },
  );
  testWidgets(
    'dashboard keeps missing score unavailable and provenance secondary',
    (t) async {
      addTearDown(t.view.reset);
      final a = Attempts()
        ..noScores = true
        ..empty = true;
      await open(t, AttemptDashboardScreen(api: a));
      expect(find.text('No scored attempts yet'), findsOneWidget);
      expect(find.text('0.0%'), findsNothing);
      expect(find.text('Question provenance'), findsNothing);
      expect(find.text('Recent activity'), findsOneWidget);
    },
  );
  testWidgets(
    'certificate collection shows issued records and verification action',
    (t) async {
      addTearDown(t.view.reset);
      await open(t, OnCertificatesScreen(api: Certificates()));
      expect(find.text('Example QA Learner'), findsNWidgets(2));
      expect(find.text('Revoked'), findsOneWidget);
      await t.tap(find.text('Verify and download').first);
      await t.pumpAndSettle();
      expect(
        find.text('Destination /v1/certificates/QA-POLYGON'),
        findsOneWidget,
      );
    },
  );
  testWidgets('workspace errors never masquerade as empty data', (t) async {
    addTearDown(t.view.reset);
    for (final status in [401, 403, 404, 503]) {
      final expected = status == 401
          ? 'Sign in again'
          : status == 403
          ? 'Access unavailable'
          : 'This section is unavailable';
      for (final child in [
        AttemptHistoryScreen(
          api: Attempts()..error = AttemptReviewApiException(status),
        ),
        AttemptDashboardScreen(
          api: Attempts()..error = AttemptReviewApiException(status),
        ),
        OnStudyDashboardScreen(
          historyApi: Studies()..error = StudyHistoryApiException(status),
          attemptApi: Attempts()..empty = true,
        ),
        OnCertificatesScreen(
          api: Certificates()..error = CertificateCollectionException(status),
        ),
      ]) {
        await open(t, child, width: 390);
        expect(find.text(expected), findsWidgets);
        expect(find.text('Retry'), findsWidgets);
        expect(find.text('No studies yet'), findsNothing);
        expect(find.text('No certificates issued yet'), findsNothing);
        expect(t.takeException(), isNull);
      }
    }
  });
  testWidgets(
    'loading remains visible without inventing empty or score values',
    (t) async {
      addTearDown(t.view.reset);
      final a = Attempts()..gate = Completer<AttemptHistoryPage>();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 900);
      await t.pumpWidget(app(AttemptHistoryScreen(api: a)));
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('No quiz attempts yet'), findsNothing);
      a.gate!.complete(
        const AttemptHistoryPage(items: [], total: 0, limit: 20, offset: 0),
      );
      await t.pumpAndSettle();
      expect(find.text('No quiz attempts yet'), findsOneWidget);
    },
  );
  testWidgets(
    'empty certificate collection does not offer issue or legacy private public tabs',
    (t) async {
      addTearDown(t.view.reset);
      await open(t, OnCertificatesScreen(api: Certificates()..empty = true));
      expect(find.text('No certificates issued yet'), findsOneWidget);
      expect(find.text('Issue completion certificate'), findsNothing);
      expect(find.byType(TabBar), findsNothing);
    },
  );
  for (final locale in ['en', 'pt', 'th']) {
    testWidgets(
      'workspace layouts fit $locale phones tablets desktops and enlarged text',
      (t) async {
        addTearDown(t.view.reset);
        for (final width in [390.0, 800.0, 1440.0]) {
          for (final dark in [false, true]) {
            for (final scale in [1.0, 1.5]) {
              final screens = [
                OnStudyDashboardScreen(
                  historyApi: Studies(),
                  attemptApi: Attempts(),
                ),
                AttemptDashboardScreen(api: Attempts()),
                AttemptHistoryScreen(api: Attempts()),
                OnCertificatesScreen(api: Certificates()),
              ];
              for (var i = 0; i < screens.length; i++) {
                await open(
                  t,
                  screens[i],
                  width: width,
                  locale: locale,
                  dark: dark,
                  scale: scale,
                );
                expect(
                  t.takeException(),
                  isNull,
                  reason: 'screen=$i width=$width dark=$dark scale=$scale',
                );
                final folder =
                    Platform.environment['CERTIFICATIONS_WORKSPACE_REVIEW'];
                if (folder != null &&
                    scale == 1 &&
                    locale == 'en' &&
                    (!dark || width == 1440)) {
                  await expectLater(
                    find.byType(MaterialApp),
                    matchesGoldenFile(
                      '$folder/workspace-$i-${width.toInt()}-${dark ? 'dark' : 'light'}.png',
                    ),
                  );
                }
              }
            }
          }
        }
      },
    );
  }
}
