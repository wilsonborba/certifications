import 'dart:async';

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/dal/remote/certifications_api_client.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/domain/models/public_question_catalog.dart';
import 'package:certifications/domain/services/public_question_api_service.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/question_authoring_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

AuthoringQuestion _question() => AuthoringQuestion.fromJson({
  'id': 'q1',
  'version_id': 'qv1',
  'version_num': 1,
  'language': 'en',
  'origin': 'generated_with_cortex',
  'prompt': 'Which option is correct?',
  'alternatives': [
    {'id': 'a', 'text': 'Correct option'},
    {'id': 'b', 'text': 'Other option'},
  ],
  'correct_id': 'a',
  'explanation': 'The first option is correct.',
  'citation_ref': 'p. 1',
  'visuals': [],
});

AuthoringQuestionPreview _previewOf(AuthoringQuestion q) =>
    AuthoringQuestionPreview.fromJson({
      'id': q.id,
      'version_id': q.versionId,
      'version_num': q.versionNumber,
      'language': q.language,
      'origin': q.origin,
      'source_scope': q.sourceScope,
      'prompt': q.prompt,
      'alternatives': [
        for (final a in q.alternatives) {'id': a.id, 'text': a.text},
      ],
      'visuals': [
        for (final v in q.visuals)
          {'id': v.id, 'mime_type': v.mimeType, 'created_at': v.createdAt},
      ],
    });

class _LifecycleStudies extends StudyApiService {
  @override
  Future<Study> get(String id) async => Study.fromJson({
    'id': id,
    'quiz_id': 'quiz1',
    'quiz_version_id': 'v1',
    'quiz_lifecycle': 'draft',
    'can_edit': true,
    'can_finalize': true,
    'can_publish': true,
    'answer_knowledge_known': true,
  });
}

class _FakeQuestionAuthoringService extends QuestionAuthoringService {
  _FakeQuestionAuthoringService()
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
  Future<AuthoringQuestion> revealForEdit({
    required String studyId,
    required String questionId,
    required String expectedVersionId,
  }) => getForEdit(studyId, questionId);
  int confirms = 0;
  int publishes = 0;
  List<AuthoringAlternative>? updatedAlternatives;
  String? updatedCorrectId;
  String? updatedExplanation;
  Completer<CsvImportResult>? previewCompleter;
  String? previewCsvText;
  String? confirmedCsvText;
  List<AuthoringQuestion> questions = [_question()];
  CsvImportResult preview = CsvImportResult.fromJson({
    'preview_only': true,
    'imported_count': 0,
    'valid_rows': [
      {
        'row_number': 2,
        'language': 'en',
        'prompt': 'Valid row',
        'correct_id': 'a',
      },
    ],
    'invalid_rows': [
      {'row_number': 3, 'error': 'invalid_prompt'},
    ],
    'questions': [],
  });

  Completer<AuthoringQuestion>? editGate;
  int editReads = 0;
  int previewReads = 0;
  @override
  Future<List<AuthoringQuestionPreview>> listPreview(String studyId) async {
    previewReads++;
    return questions.map(_previewOf).toList(growable: false);
  }

  @override
  Future<AuthoringQuestion> getForEdit(
    String studyId,
    String questionId,
  ) async {
    editReads++;
    if (editGate != null) return editGate!.future;
    return questions.firstWhere((q) => q.id == questionId);
  }

  @override
  Future<List<AuthoringQuestion>> list(String studyId) async => questions;

  @override
  Future<AuthoringQuestion> create({
    required String studyId,
    required String language,
    required String prompt,
    required List<AuthoringAlternative> alternatives,
    required String correctId,
    required String explanation,
    String citationRef = '',
  }) async => _question();

  @override
  Future<AuthoringQuestion> update({
    required String studyId,
    required AuthoringQuestion question,
    required String language,
    required String prompt,
    required List<AuthoringAlternative> alternatives,
    required String correctId,
    required String explanation,
    required String citationRef,
  }) async {
    updatedAlternatives = alternatives;
    updatedCorrectId = correctId;
    updatedExplanation = explanation;
    return _question();
  }

  @override
  Future<CsvImportResult> previewCsv({
    required String studyId,
    required String csvText,
  }) async {
    previewCsvText = csvText;
    return previewCompleter?.future ?? preview;
  }

  @override
  Future<CsvImportResult> confirmCsv({
    required String studyId,
    required String csvText,
  }) async {
    confirms++;
    confirmedCsvText = csvText;
    return CsvImportResult.fromJson({
      'preview_only': false,
      'imported_count': 1,
      'valid_rows': [],
      'invalid_rows': [],
      'questions': [_question().toJsonForTest()],
    });
  }

  @override
  Future<PublishedQuiz> publish({
    required String studyId,
    required String title,
    required List<String> tags,
    String? expectedQuizVersionId,
  }) async {
    expect(expectedQuizVersionId, 'v1');
    publishes++;
    return PublishedQuiz.fromJson({
      'id': 'quiz1',
      'title': title,
      'question_count': 1,
    });
  }
}

extension on AuthoringQuestion {
  Map<String, dynamic> toJsonForTest() => {
    'id': id,
    'version_id': versionId,
    'version_num': versionNumber,
    'language': language,
    'origin': origin,
    'prompt': prompt,
    'alternatives': alternatives.map((item) => item.toJson()).toList(),
    'correct_id': correctId,
    'explanation': explanation,
    'citation_ref': citationRef,
    'visuals': [],
  };
}

class _FakePublicQuestionService extends PublicQuestionApiService {
  _FakePublicQuestionService()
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

  final queries = <String?>[];
  final reused = <List<String>>[];
  Future<PublicQuestionCatalogPage> Function(String?, int)? respond;

  @override
  Future<PublicQuestionCatalogPage> search({
    String? query,
    String? language,
    String? origin,
    required int limit,
    required int offset,
  }) async {
    queries.add(query);
    if (respond != null) return respond!(query, offset);
    return const PublicQuestionCatalogPage(
      items: [],
      limit: 20,
      offset: 0,
      hasMore: false,
    );
  }

  @override
  Future<PublicQuestionReuseResult> reuseSelected({
    required String studyId,
    required List<String> questionVersionIds,
  }) async {
    reused.add(List.of(questionVersionIds));
    return const PublicQuestionReuseResult(
      quizId: 'quiz1',
      quizVersionId: 'version1',
      addedCount: 0,
      alreadyPresentCount: 0,
      totalQuestionCount: 1,
    );
  }
}

Widget _app({required Widget home}) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
  routes: {
    '/v1/quizzes/quiz1': (context) => Scaffold(
      body: Text(
        'Published presentation ${ModalRoute.of(context)!.settings.name}',
      ),
    ),
  },
);

PublicQuestionCatalogPage _publicPage(String id, String prompt) =>
    PublicQuestionCatalogPage(
      items: [
        PublicQuestionCatalogItem(
          questionVersionId: id,
          quizTitle: 'Public geometry',
          tags: const [],
          language: 'en',
          origin: 'supplied_by_creator',
          prompt: prompt,
          alternatives: const ['One', 'Two'],
        ),
      ],
      limit: 20,
      offset: 0,
      hasMore: false,
    );

Future<void> _openPicker(
  WidgetTester t,
  _FakeQuestionAuthoringService authoring,
  _FakePublicQuestionService catalog,
) async {
  await t.pumpWidget(
    _app(
      home: QuestionAuthoringScreen(
        studyApiService: _LifecycleStudies(),
        studyId: 'study1',
        studyTitle: 'Study title',
        onPublished: () {},
        authoringService: authoring,
        publicQuestionService: catalog,
      ),
    ),
  );
  await t.pumpAndSettle();
  final openPicker = find.byKey(const Key('open-public-question-picker'));
  await t.ensureVisible(openPicker);
  await t.tap(openPicker);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'picker debounces, ignores stale results and retains selected immutable IDs',
    (t) async {
      t.view.physicalSize = const Size(1000, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.view.physicalSize = const Size(390, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final authoring = _FakeQuestionAuthoringService(),
          catalog = _FakePublicQuestionService();
      final old = Completer<PublicQuestionCatalogPage>(),
          newest = Completer<PublicQuestionCatalogPage>();
      catalog.respond = (query, _) {
        if (query == 'old') return old.future;
        if (query == 'new') return newest.future;
        return Future.value(
          const PublicQuestionCatalogPage(
            items: [],
            limit: 20,
            offset: 0,
            hasMore: false,
          ),
        );
      };
      await _openPicker(t, authoring, catalog);
      final field = find.byKey(const Key('public-question-search'));
      await t.ensureVisible(field);
      await t.enterText(field, 'old');
      await t.pump(const Duration(milliseconds: 299));
      expect(catalog.queries, [null]);
      await t.pump(const Duration(milliseconds: 1));
      expect(catalog.queries, [null, 'old']);
      await t.enterText(field, 'new');
      await t.pump(const Duration(milliseconds: 300));
      newest.complete(_publicPage('qv-new', 'New public question'));
      await t.pumpAndSettle();
      old.complete(_publicPage('qv-old', 'Old public question'));
      await t.pumpAndSettle();
      expect(find.text('Old public question'), findsNothing);
      final result = find.byKey(const ValueKey('public-question-qv-new'));
      await t.ensureVisible(result);
      await t.tap(result);
      await t.pumpAndSettle();
      await t.ensureVisible(field);
      await t.enterText(field, 'none');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(find.byType(InputChip), findsOneWidget);
      final reuse = find.byKey(const Key('reuse-selected-questions'));
      await t.ensureVisible(reuse);
      await t.tap(reuse);
      await t.pumpAndSettle();
      expect(catalog.reused.single, ['qv-new']);
      expect(authoring.editReads, 0);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'picker Enter and clear cancel debounce and expose retry errors',
    (t) async {
      t.view.physicalSize = const Size(1000, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final authoring = _FakeQuestionAuthoringService(),
          catalog = _FakePublicQuestionService();
      catalog.respond = (query, _) async {
        if (query == 'bad') throw const FormatException('bad response');
        return const PublicQuestionCatalogPage(
          items: [],
          limit: 20,
          offset: 0,
          hasMore: false,
        );
      };
      await _openPicker(t, authoring, catalog);
      final field = find.byKey(const Key('public-question-search'));
      await t.ensureVisible(field);
      await t.enterText(field, 'bad');
      await t.pump(const Duration(milliseconds: 100));
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pumpAndSettle();
      expect(catalog.queries, [null, 'bad']);
      expect(
        find.text(t.element(field).tr('questionResponseInvalid')),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextButton, 'Retry'), findsWidgets);
      final clear = find.byKey(const Key('clear-public-question-search'));
      await t.ensureVisible(clear);
      await t.tap(clear);
      await t.pumpAndSettle();
      expect(catalog.queries, [null, 'bad', null]);
      expect(t.widget<TextField>(field).controller!.text, isEmpty);
    },
  );

  testWidgets('Edit rejects a revision that changed after neutral preview', (
    t,
  ) async {
    final service = _FakeQuestionAuthoringService();
    await t.pumpWidget(
      _app(
        home: QuestionAuthoringScreen(
          studyApiService: _LifecycleStudies(),
          studyId: 'study1',
          studyTitle: 'Study title',
          onPublished: () {},
          authoringService: service,
          publicQuestionService: _FakePublicQuestionService(),
        ),
      ),
    );
    await t.pumpAndSettle();
    final q = service.questions.single;
    service.questions = [
      AuthoringQuestion.fromJson({
        'id': q.id,
        'version_id': 'new-version',
        'version_num': 2,
        'language': q.language,
        'origin': q.origin,
        'prompt': q.prompt,
        'alternatives': q.alternatives.map((a) => a.toJson()).toList(),
        'correct_id': q.correctId,
        'explanation': q.explanation,
        'citation_ref': '',
        'visuals': [],
      }),
    ];
    final edit = find.byTooltip('Edit question');
    await t.ensureVisible(edit);
    await t.pumpAndSettle();
    await t.tap(edit);
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(
      find.text('This question changed. Reload it before editing.'),
      findsOneWidget,
    );
    expect(service.editReads, 1);
  });

  testWidgets(
    'late explicit Edit response cannot open an answer dialog on a learner route',
    (t) async {
      t.view.physicalSize = const Size(1000, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final service = _FakeQuestionAuthoringService()
        ..editGate = Completer<AuthoringQuestion>();
      await t.pumpWidget(
        _app(
          home: QuestionAuthoringScreen(
            studyApiService: _LifecycleStudies(),
            studyId: 'study1',
            studyTitle: 'Study title',
            onPublished: () {},
            authoringService: service,
            publicQuestionService: _FakePublicQuestionService(),
          ),
        ),
      );
      await t.pumpAndSettle();
      final edit = find.byTooltip('Edit question');
      await t.ensureVisible(edit);
      await t.pumpAndSettle();
      await t.tap(edit);
      await t.pump();
      expect(service.editReads, 1);
      final nav = Navigator.of(t.element(find.byType(QuestionAuthoringScreen)));
      unawaited(
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                const Scaffold(body: Text('Learner consent fixture')),
          ),
        ),
      );
      await t.pumpAndSettle();
      service.editGate!.complete(_question());
      await t.pumpAndSettle();
      expect(find.text('Learner consent fixture'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('The first option is correct.'), findsNothing);
    },
  );

  testWidgets(
    'primary workspace shows only the selected question with accessible navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = _FakeQuestionAuthoringService();
      service.questions = [
        _question(),
        AuthoringQuestion.fromJson({
          'id': 'q2',
          'version_id': 'qv2',
          'version_num': 1,
          'language': 'en',
          'origin': 'supplied_by_creator',
          'prompt': 'Second question',
          'alternatives': [
            {'id': 'a', 'text': 'A'},
            {'id': 'b', 'text': 'B'},
          ],
          'correct_id': 'b',
          'explanation': 'Second explanation',
          'citation_ref': '',
          'visuals': [],
        }),
      ];
      await tester.pumpWidget(
        _app(
          home: QuestionAuthoringScreen(
            studyApiService: _LifecycleStudies(),
            studyId: 'study1',
            studyTitle: 'Two questions',
            onPublished: () {},
            authoringService: service,
            publicQuestionService: _FakePublicQuestionService(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('The first option is correct.'), findsNothing);
      expect(find.text('Second explanation'), findsNothing);
      expect(find.byKey(const Key('authoring-manual-card')), findsOneWidget);
      expect(
        find.byKey(const Key('open-public-question-picker')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('authoring-next-question')),
      );
      await tester.tap(find.byKey(const Key('authoring-next-question')));
      await tester.pumpAndSettle();
      expect(find.text('Second explanation'), findsNothing);
      expect(find.text('The first option is correct.'), findsNothing);
    },
  );

  testWidgets(
    'composition never reads or displays answer keys before explicit Edit',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = _FakeQuestionAuthoringService();
      await tester.pumpWidget(
        _app(
          home: QuestionAuthoringScreen(
            studyApiService: _LifecycleStudies(),
            studyId: 'study1',
            studyTitle: 'Study title',
            onPublished: () {},
            authoringService: service,
            publicQuestionService: _FakePublicQuestionService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Which option is correct?'), findsOneWidget);
      expect(find.text('A. Correct option'), findsOneWidget);
      expect(find.text('The first option is correct.'), findsNothing);
      expect(service.editReads, 0);
      expect(find.byIcon(Icons.check_circle), findsNothing);
      await tester.ensureVisible(find.byTooltip('Edit question'));
      await tester.ensureVisible(find.byTooltip('Edit question'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit question'));
      await tester.pumpAndSettle();
      expect(service.editReads, 1);
      expect(find.widgetWithText(TextField, 'Explanation'), findsOneWidget);
      expect(find.text('The first option is correct.'), findsOneWidget);
    },
  );

  testWidgets('editing a question preserves all existing alternative IDs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeQuestionAuthoringService();
    final alternatives = [
      {'id': 'answer1', 'text': 'First'},
      {'id': 'answer2', 'text': 'Second'},
      {'id': 'answer3', 'text': 'Third'},
      {'id': 'answer4', 'text': 'Fourth'},
      {'id': 'answer5', 'text': 'Fifth'},
    ];
    service.questions = [
      AuthoringQuestion.fromJson({
        'id': 'q-five',
        'version_id': 'qv-five',
        'version_num': 1,
        'language': 'en',
        'origin': 'supplied_by_creator',
        'prompt': 'Five choices?',
        'alternatives': alternatives,
        'correct_id': 'answer5',
        'explanation': 'Original explanation',
        'citation_ref': '',
        'visuals': [],
      }),
    ];
    await tester.pumpWidget(
      _app(
        home: QuestionAuthoringScreen(
          studyApiService: _LifecycleStudies(),
          studyId: 'study1',
          studyTitle: 'Study title',
          onPublished: () {},
          authoringService: service,
          publicQuestionService: _FakePublicQuestionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byTooltip('Edit question'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit question'));
    await tester.pumpAndSettle();
    // Prompt, five preserved alternatives, explanation, and supporting source.
    expect(find.byType(TextField), findsNWidgets(8));
    expect(find.text('ANSWER5'), findsOneWidget);

    final explanation = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Explanation',
    );
    await tester.enterText(explanation, 'Revised explanation');
    await tester.tap(find.text('Save question'));
    await tester.pumpAndSettle();

    expect(
      service.updatedAlternatives
          ?.map((alternative) => (alternative.id, alternative.text))
          .toList(),
      [
        ('answer1', 'First'),
        ('answer2', 'Second'),
        ('answer3', 'Third'),
        ('answer4', 'Fourth'),
        ('answer5', 'Fifth'),
      ],
    );
    expect(service.updatedCorrectId, 'answer5');
    expect(service.updatedExplanation, 'Revised explanation');
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing CSV during preview discards the stale result', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeQuestionAuthoringService()
      ..preview = CsvImportResult.fromJson({
        'preview_only': true,
        'imported_count': 0,
        'valid_rows': [
          {
            'row_number': 2,
            'language': 'en',
            'prompt': 'Valid row',
            'correct_id': 'a',
          },
        ],
        'invalid_rows': [],
        'questions': [],
      })
      ..previewCompleter = Completer<CsvImportResult>();
    await tester.pumpWidget(
      _app(
        home: QuestionAuthoringScreen(
          studyApiService: _LifecycleStudies(),
          studyId: 'study1',
          studyTitle: 'Study title',
          onPublished: () {},
          authoringService: service,
          publicQuestionService: _FakePublicQuestionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final importBtn = find.text('Import CSV');
    await tester.ensureVisible(importBtn);
    await tester.tap(importBtn);
    await tester.pumpAndSettle();
    final csvField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.style?.fontFamily == 'monospace',
    );
    expect(csvField, findsOneWidget);
    final previewText = tester.widget<TextField>(csvField).controller!.text;

    final previewButton = find.text('Preview');
    expect(previewButton, findsOneWidget);
    await tester.tap(previewButton);
    await tester.pump();
    expect(service.previewCsvText, previewText);
    await tester.enterText(
      csvField,
      '$previewText\n# edited after preview started',
    );
    service.previewCompleter!.complete(service.preview);
    await tester.pump();
    await tester.pump();

    expect(find.text('Valid rows: 1'), findsNothing);
    final confirmButton = find.widgetWithText(
      FilledButton,
      'Import valid rows',
    );
    expect(confirmButton, findsOneWidget);
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);
    expect(service.confirms, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty public search shows no-results text, not a range', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _app(
        home: QuestionAuthoringScreen(
          studyApiService: _LifecycleStudies(),
          studyId: 'study1',
          studyTitle: 'Study title',
          onPublished: () {},
          authoringService: _FakeQuestionAuthoringService(),
          publicQuestionService: _FakePublicQuestionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final openPicker = find.byKey(const Key('open-public-question-picker'));
    await tester.ensureVisible(openPicker);
    await tester.tap(openPicker);
    await tester.pumpAndSettle();

    expect(find.text('No public questions found.'), findsOneWidget);
    expect(find.text('Showing 1-0'), findsNothing);
    expect(find.text('1–0'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid CSV rows stay visible and block confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeQuestionAuthoringService();
    await tester.pumpWidget(
      _app(
        home: QuestionAuthoringScreen(
          studyApiService: _LifecycleStudies(),
          studyId: 'study1',
          studyTitle: 'Study title',
          onPublished: () {},
          authoringService: service,
          publicQuestionService: _FakePublicQuestionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final importBtn = find.text('Import CSV');
    await tester.ensureVisible(importBtn);
    await tester.tap(importBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();

    expect(find.text('Valid rows: 1'), findsOneWidget);
    expect(find.text('Invalid rows: 1'), findsOneWidget);
    expect(find.text('Row 3 is invalid'), findsOneWidget);
    expect(service.confirms, 0);
  });

  testWidgets('publishing requires a separate final confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeQuestionAuthoringService();
    var publishedCallback = false;
    await tester.pumpWidget(
      _app(
        home: QuestionAuthoringScreen(
          studyApiService: _LifecycleStudies(),
          studyId: 'study1',
          studyTitle: 'Study title',
          onPublished: () => publishedCallback = true,
          authoringService: service,
          publicQuestionService: _FakePublicQuestionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Publish quiz'),
      find.byType(Scrollable).first,
      const Offset(0, -450),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish quiz'));
    await tester.pumpAndSettle();
    expect(find.textContaining('public and final'), findsOneWidget);
    expect(service.publishes, 0);

    await tester.tap(find.text('Publish now'));
    await tester.pumpAndSettle();
    expect(service.publishes, 1);
    expect(publishedCallback, isTrue);
    expect(
      find.text('Published presentation /v1/quizzes/quiz1'),
      findsOneWidget,
    );
    expect(find.byType(QuestionAuthoringScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
