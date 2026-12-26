import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/question_authoring_screen.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/quiz_creation_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> get preview => {
  'id': 'q',
  'version_id': 'v',
  'version_num': 1,
  'language': 'en',
  'origin': 'generated_with_cortex',
  'prompt': 'Neutral question',
  'alternatives': [
    {'id': 'a', 'text': 'One'},
    {'id': 'b', 'text': 'Two'},
  ],
  'visuals': [],
};

class Author extends QuestionAuthoringService {
  int reveals = 0;
  @override
  Future<List<AuthoringQuestionPreview>> listPreview(String id) async => [
    AuthoringQuestionPreview.fromJson(preview),
  ];
  @override
  Future<AuthoringQuestion> revealForEdit({
    required String studyId,
    required String questionId,
    required String expectedVersionId,
  }) async {
    reveals++;
    return AuthoringQuestion.fromJson({
      ...preview,
      'correct_id': 'a',
      'explanation': 'EXPLICIT KEY',
    });
  }
}

class Studies extends StudyApiService {
  Studies({this.state = 'draft', this.known = false, this.available = true});
  String state;
  bool known, available;
  int finishes = 0, adopts = 0;
  @override
  Future<Study> get(String id) async {
    if (!available) throw const StudyApiException(503);
    return Study.fromJson({
      'id': id,
      'title': 'Draft example',
      'quiz_id': 'quiz',
      'quiz_version_id': 'version',
      'quiz_lifecycle': state,
      'can_edit': state == 'draft',
      'can_finalize': state == 'draft',
      'can_publish': state == 'draft' || state == 'active',
      'can_adopt_draft': state == 'legacy_unclassified',
      'answer_knowledge_known': known,
    });
  }

  @override
  Future<Study> finalizeQuiz(
    String id, {
    required String expectedQuizVersionId,
  }) async {
    finishes++;
    state = 'active';
    return get(id);
  }

  @override
  Future<Study> adoptDraft(
    String id, {
    required String? expectedQuizVersionId,
  }) async {
    adopts++;
    state = 'draft';
    return get(id);
  }
}

Widget app(Widget home) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
  onGenerateRoute: (s) => MaterialPageRoute(
    settings: s,
    builder: (_) => Scaffold(body: Text('DESTINATION ${s.name}')),
  ),
);
Future<void> composition(WidgetTester t, Studies studies, Author author) async {
  await t.binding.setSurfaceSize(const Size(1200, 1300));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    app(
      QuestionAuthoringScreen(
        studyId: 's',
        studyTitle: 'Draft example',
        onPublished: () {},
        authoringService: author,
        studyApiService: studies,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'method choice fits phone tablet desktop all locales themes and enlarged text',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.view.devicePixelRatio = 1;
      for (final width in [390.0, 800.0, 1440.0]) {
        for (final locale in ['en', 'pt', 'th']) {
          for (final dark in [false, true]) {
            t.view.physicalSize = Size(width, 900);
            await t.pumpWidget(
              MaterialApp(
                locale: Locale(locale),
                theme: ThemeData(
                  brightness: dark ? Brightness.dark : Brightness.light,
                ),
                localizationsDelegates: const [
                  AppLocalizationsDelegate(),
                  FallbackCupertinoLocalizationsDelegate(),
                  FallbackMaterialLocalizationsDelegate(),
                  DefaultWidgetsLocalizations.delegate,
                  DefaultMaterialLocalizations.delegate,
                ],
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(1.5)),
                  child: child!,
                ),
                home: const QuizCreationEntry(),
              ),
            );
            await t.pumpAndSettle();
            expect(t.takeException(), isNull, reason: '$width $locale $dark');
            expect(find.byType(FilledButton), findsNWidgets(3));
          }
        }
      }
    },
  );

  testWidgets(
    'one create entry has AI manual hybrid explicit named destinations',
    (t) async {
      for (final label in ['With AI', 'Write questions', 'Combine methods']) {
        await t.pumpWidget(app(const QuizCreationEntry()));
        await t.pumpAndSettle();
        final card = find.ancestor(
          of: find.text(label),
          matching: find.byType(AsodyaCard),
        );
        await t.ensureVisible(
          find.descendant(of: card, matching: find.byType(FilledButton)),
        );
        await t.pumpAndSettle();
        await t.tap(
          find.descendant(of: card, matching: find.byType(FilledButton)),
        );
        await t.pumpAndSettle();
        final intent = {
          'With AI': 'assessment',
          'Write questions': 'authoring',
          'Combine methods': 'hybrid',
        }[label];
        expect(
          find.text('DESTINATION /v1/studies/new?intent=$intent'),
          findsOneWidget,
        );
        await t.pumpWidget(const SizedBox());
      }
    },
  );
  testWidgets(
    'cancel reveal sends no key request; confirmation fetches selected key',
    (t) async {
      final a = Author(), s = Studies();
      await composition(t, s, a);
      expect(find.text('EXPLICIT KEY'), findsNothing);
      expect(a.reveals, 0);
      await t.tap(find.byTooltip('Edit question'));
      await t.pumpAndSettle();
      expect(find.text('Reveal the answer key?'), findsOneWidget);
      expect(a.reveals, 0);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(a.reveals, 0);
      await t.tap(find.byTooltip('Edit question'));
      await t.pumpAndSettle();
      await t.tap(find.text('Reveal and edit'));
      await t.pumpAndSettle();
      expect(a.reveals, 1);
      expect(find.text('EXPLICIT KEY'), findsOneWidget);
    },
  );
  testWidgets('active and unavailable metadata never grant editing', (t) async {
    for (final s in [Studies(state: 'active'), Studies(available: false)]) {
      final a = Author();
      await composition(t, s, a);
      expect(
        t
            .widget<IconButton>(
              find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'Edit question',
              ),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('Add or import questions'), findsNothing);
      expect(find.text('Reuse public questions'), findsNothing);
      expect(find.text('Finish quiz'), findsNothing);
      expect(a.reveals, 0);
      await t.pumpWidget(const SizedBox());
    }
  });
  testWidgets(
    'finish is separate explicit confirmation and preserves visibility',
    (t) async {
      final s = Studies();
      await composition(t, s, Author());
      await t.ensureVisible(find.text('Finish quiz'));
      await t.tap(find.text('Finish quiz'));
      await t.pumpAndSettle();
      expect(find.text('Finish this quiz?'), findsOneWidget);
      expect(s.finishes, 0);
      expect(
        find.text(
          'Finishing locks the questions and answers. It does not make the quiz public.',
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Finish quiz').last);
      await t.pumpAndSettle();
      expect(s.finishes, 1);
      expect(find.text('DESTINATION /v1/studies/s'), findsOneWidget);
    },
  );
  testWidgets('legacy draft adoption is explicit and reveals no key', (
    t,
  ) async {
    final s = Studies(state: 'legacy_unclassified'), a = Author();
    await composition(t, s, a);
    expect(
      t
          .widget<IconButton>(
            find.byWidgetPredicate(
              (w) => w is IconButton && w.tooltip == 'Edit question',
            ),
          )
          .onPressed,
      isNull,
    );
    await t.ensureVisible(find.text('Continue draft'));
    await t.tap(find.text('Continue draft'));
    await t.pumpAndSettle();
    expect(s.adopts, 1);
    expect(a.reveals, 0);
    expect(find.text('Add or import questions'), findsOneWidget);
  });
}
