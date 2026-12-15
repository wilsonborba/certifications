import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/dal/remote/certifications_api_client.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/models/public_question_catalog.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/public_question_api_service.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/components/quiz/question_visual_spec_view.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/question_authoring_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:reports_view/reports_view.dart' as reports;

const _sampleVisualSpec = <String, dynamic>{
  'visual': 'bar',
  'title': 'Monthly throughput',
  'fields': [
    {'name': 'month', 'label': 'Month', 'type': 'string', 'role': 'dimension'},
    {
      'name': 'count',
      'label': 'Count',
      'type': 'integer',
      'role': 'measure',
      'unit': 'req',
    },
  ],
  'rows': [
    {'month': 'Jan', 'count': 20},
    {'month': 'Feb', 'count': 50},
  ],
  'mapping': {
    'x': ['month'],
    'y': ['count'],
  },
  'options': <String, dynamic>{},
};

AuthoringQuestionPreview _preview({Map<String, dynamic>? visualSpec}) =>
    AuthoringQuestionPreview.fromJson({
      'id': 'question-1',
      'version_id': 'question-version-7',
      'version_num': 7,
      'language': 'en',
      'origin': 'generated_with_cortex',
      'source_scope': 'generated_from_current_selected_sources',
      'prompt': 'Which month has the highest throughput?',
      'alternatives': [
        {'id': 'a', 'text': 'January'},
        {'id': 'b', 'text': 'February'},
      ],
      'visuals': const [],
      if (visualSpec != null) 'visual_spec': visualSpec,
    });

class _FakeAuthoring extends QuestionAuthoringService {
  _FakeAuthoring(this.previews)
    : super(
        client: CertificationsApiClient(
          client: MockClient((_) async => http.Response('{}', 200)),
          request:
              ({
                required method,
                required url,
                headers,
                body,
                queryParams,
              }) async => http.Response('{}', 200),
        ),
      );

  final List<AuthoringQuestionPreview> previews;
  int editReads = 0;

  @override
  Future<List<AuthoringQuestionPreview>> listPreview(String studyId) async =>
      previews;

  @override
  Future<AuthoringQuestion> revealForEdit({
    required String studyId,
    required String questionId,
    required String expectedVersionId,
  }) async {
    editReads++;
    throw StateError('Preview must not reveal answers');
  }
}

class _FakeStudyApi extends StudyApiService {
  _FakeStudyApi()
    : super(
        adapter: ApiAdapter(
          client: MockClient((_) async => http.Response('{}', 200)),
          csrfTokenProvider: () => null,
        ),
      );

  @override
  Future<Study> get(String id) async => Study.fromJson({
    'study': {
      'id': id,
      'title': 'Visual study',
      'quiz_id': 'quiz1',
      'quiz_version_id': 'v1',
      'quiz_lifecycle': 'draft',
      'can_edit': true,
      'can_finalize': true,
      'can_publish': true,
      'answer_knowledge_known': false,
    },
    'sources': const [],
  });
}

class _FakePublicQuestions extends PublicQuestionApiService {
  _FakePublicQuestions()
    : super(
        client: CertificationsApiClient(
          client: MockClient((_) async => http.Response('{}', 200)),
          request:
              ({
                required method,
                required url,
                headers,
                body,
                queryParams,
              }) async => http.Response('{}', 200),
        ),
      );

  @override
  Future<PublicQuestionCatalogPage> search({
    String? query,
    String? language,
    String? origin,
    int limit = 12,
    int offset = 0,
  }) async => PublicQuestionCatalogPage(
    items: const [],
    limit: limit,
    offset: offset,
    hasMore: false,
    total: 0,
  );
}

void main() {
  testWidgets(
    'Compose quiz removes manual Reports visual picker and renders model visual_spec natively',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authoring = _FakeAuthoring([
        _preview(visualSpec: _sampleVisualSpec),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizationsDelegate(),
            FallbackMaterialLocalizationsDelegate(),
            DefaultWidgetsLocalizations.delegate,
            DefaultMaterialLocalizations.delegate,
          ],
          home: QuestionAuthoringScreen(
            studyId: 'study-1',
            studyTitle: 'Visual study',
            onPublished: () {},
            authoringService: authoring,
            publicQuestionService: _FakePublicQuestions(),
            studyApiService: _FakeStudyApi(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Manual Reports visual picker button and prompt card must be absent.
      expect(find.text('Add Reports visual'), findsNothing);
      expect(find.text('Adicionar visual do Reports'), findsNothing);
      expect(
        find.text(
          'Choose a readable Reports dataset and use its published visual. The rendered image is saved to this question version.',
        ),
        findsNothing,
      );

      // Generated visual_spec renders natively via reports_view without revealing answers.
      expect(find.byType(QuestionVisualSpecView), findsOneWidget);
      expect(find.text('Monthly throughput'), findsOneWidget);
      expect(find.byType(reports.VerticalBarChart), findsOneWidget);
      expect(authoring.editReads, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
