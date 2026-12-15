import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/models/attempt_review.dart';
import 'package:certifications/domain/models/study_history.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/domain/services/study_history_api_service.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/presentation/widgets/study_dashboard/on_study_dashboard.dart';

class _MemoryStorage extends LocalSourceAdapter {
  _MemoryStorage() : super(namespace: 'test.studies.sidebar');
  final Map<String, dynamic> _data = {};

  @override
  Future<T?> read<T>(String key) async => _data[key] as T?;

  @override
  Future<void> upsert(String key, dynamic value) async => _data[key] = value;
}

class _StubStudiesApi extends StudyHistoryApiService {
  _StubStudiesApi(this.items);
  final List<Map<String, dynamic>> items;
  final List<StudyHistoryQuery> queries = [];

  @override
  Future<StudyHistoryPage> list(StudyHistoryQuery q) async {
    queries.add(q);
    return StudyHistoryPage.fromJson({
      'items': items,
      'total': items.length,
      'limit': q.limit,
      'offset': q.offset,
      'available_tags': const [],
    });
  }
}

class _StubAttemptsApi extends AttemptReviewApiService {
  _StubAttemptsApi({this.inProgress = const []});
  final List<AttemptHistoryItem> inProgress;

  @override
  Future<AttemptHistoryPage> listAttempts(AttemptHistoryQuery q) async =>
      AttemptHistoryPage(
        items: inProgress,
        total: inProgress.length,
        limit: q.limit,
        offset: q.offset,
      );
}

Widget _wrapApp(
  Widget child, {
  AppPreferences? preferences,
  SessionService? session,
  Locale locale = const Locale('en'),
}) {
  final prefs =
      preferences ??
      (AppPreferences(storage: _MemoryStorage())
        ..locale = locale
        ..themeMode = ThemeMode.light);
  final sess =
      session ??
      (SessionService()
        ..email = 'wilson.qa@example.test'
        ..status = SessionStatus.authenticated);
  return AppPreferencesScope(
    preferences: prefs,
    child: AnimatedBuilder(
      animation: prefs,
      builder: (context, _) => MaterialApp(
        navigatorKey: NavigationService.navigatorKey,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: prefs.themeMode,
        locale: prefs.locale ?? locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          FallbackCupertinoLocalizationsDelegate(),
          FallbackMaterialLocalizationsDelegate(),
          DefaultWidgetsLocalizations.delegate,
          DefaultMaterialLocalizations.delegate,
        ],
        onGenerateRoute: (settings) => MaterialPageRoute(
          settings: settings,
          builder: (_) => Scaffold(body: Text('ROUTE ${settings.name}')),
        ),
        home: WorkspaceSessionScope(session: sess, child: child),
      ),
    ),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting());

  testWidgets(
    'Studies screen removes Expired chip, shows effective Draft/Active semantic status, inline expandable stats, and non-redundant menu',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 1000);
      addTearDown(tester.view.reset);

      final studies = _StubStudiesApi([
        {
          'id': 'gg-test',
          'title': 'gg-test',
          'description': 'Draft quiz notes for review',
          'status': 'active',
          'quiz_id': 'quiz-draft-1',
          'quiz_lifecycle': 'draft',
          'can_edit': true,
          'can_finalize': true,
          'answer_knowledge_known': true,
          'source_count': 3,
          'question_count': 12,
          'ai_question_count': 8,
          'creator_question_count': 4,
          'attempt_count': 2,
          'created_at': 1760000000,
          'updated_at': 1760086400,
        },
        {
          'id': 'active-cert',
          'title': 'Finalized Geometry Exam',
          'description': '',
          'status': 'active',
          'quiz_id': 'quiz-active-2',
          'quiz_lifecycle': 'active',
          'can_edit': false,
          'answer_knowledge_known': false,
          'source_count': 2,
          'question_count': 10,
          'ai_question_count': 10,
          'creator_question_count': 0,
          'attempt_count': 4,
          'created_at': 1760000000,
          'updated_at': 1760090000,
        },
        {
          'id': 'resume-study',
          'title': 'In-Progress Physics Check',
          'status': 'active',
          'quiz_id': 'quiz-resume-3',
          'quiz_lifecycle': 'active',
          'source_count': 1,
          'question_count': 5,
          'ai_question_count': 5,
          'creator_question_count': 0,
          'attempt_count': 1,
          'created_at': 1760000000,
          'updated_at': 1760092000,
        },
      ]);

      final attempts = _StubAttemptsApi(
        inProgress: [
          AttemptHistoryItem.fromJson({
            'id': 'att-3',
            'quiz_id': 'quiz-resume-3',
            'quiz_title': 'In-Progress Physics Check',
            'quiz_origin': 'generated_with_cortex',
            'quiz_version_id': 'qv-3',
            'status': 'in_progress',
            'started_at': 1760091000,
          }),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: OnStudyDashboardScreen(
              historyApi: studies,
              attemptApi: attempts,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Status filter bar has All, Draft, Active and NEVER Expired.
      expect(
        find.byKey(const ValueKey('study-status-chip-all')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('study-status-chip-draft')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('study-status-chip-active')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('study-status-chip-expired')),
        findsNothing,
      );
      expect(find.text('Expired'), findsNothing);

      // gg-test (study.status=active, quiz_lifecycle=draft) shows Draft badge + Practice mode badge + blue Continue draft button.
      final draftBadge = find.byKey(
        const ValueKey('study-status-badge-gg-test'),
      );
      expect(
        find.descendant(of: draftBadge, matching: find.text('Draft')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: draftBadge, matching: find.text('Active')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('study-practice-badge-gg-test')),
        findsOneWidget,
      );

      final draftButton = tester.widget<FilledButton>(
        find.byKey(const ValueKey('study-primary-action-gg-test')),
      );
      expect(
        draftButton.style?.backgroundColor?.resolve(const {}),
        NovaColors.blue,
      );

      // Finalized study shows Active badge + emerald Open assessment button.
      final activeBadge = find.byKey(
        const ValueKey('study-status-badge-active-cert'),
      );
      expect(
        find.descendant(of: activeBadge, matching: find.text('Active')),
        findsOneWidget,
      );
      final activeButton = tester.widget<FilledButton>(
        find.byKey(const ValueKey('study-primary-action-active-cert')),
      );
      expect(
        activeButton.style?.backgroundColor?.resolve(const {}),
        NovaColors.emerald,
      );

      // Study with in-progress attempt shows amber Resume attempt button.
      final resumeButton = tester.widget<FilledButton>(
        find.byKey(const ValueKey('study-primary-action-resume-study')),
      );
      expect(
        resumeButton.style?.backgroundColor?.resolve(const {}),
        NovaColors.amber,
      );

      // Expand inline card details via chevron button.
      expect(find.text('AI: 8 · Creator: 4'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('study-expand-gg-test')));
      await tester.pumpAndSettle();

      final details = find.byKey(const ValueKey('study-details-gg-test'));
      expect(details, findsOneWidget);
      expect(
        find.descendant(of: details, matching: find.text('Files')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('Questions')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('12')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('AI: 8 · Creator: 4')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('Attempts')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('Practice mode')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: details,
          matching: find.text('Draft quiz notes for review'),
        ),
        findsOneWidget,
      );

      // Expand finalized study too and confirm Eligible certificate status.
      await tester.tap(find.byKey(const ValueKey('study-expand-active-cert')));
      await tester.pumpAndSettle();
      final activeDetails = find.byKey(
        const ValueKey('study-details-active-cert'),
      );
      expect(
        find.descendant(of: activeDetails, matching: find.text('Eligible')),
        findsOneWidget,
      );

      // Collapse gg-test details.
      await tester.tap(find.byKey(const ValueKey('study-expand-gg-test')));
      await tester.pumpAndSettle();

      // Overflow menu on gg-test omits Quick info and omits redundant Continue draft.
      await tester.tap(find.byKey(const ValueKey('study-menu-gg-test')));
      await tester.pumpAndSettle();
      expect(find.text('Quick info'), findsNothing);
      expect(find.byType(PopupMenuItem<String>), findsNWidgets(2));
      expect(
        find.widgetWithText(PopupMenuItem<String>, 'Continue draft'),
        findsNothing,
      );
      expect(
        find.widgetWithText(PopupMenuItem<String>, 'Rename study'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(PopupMenuItem<String>, 'Delete'),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Overflow menu on active-cert omits Quick info and omits redundant Open quiz.
      await tester.tap(find.byKey(const ValueKey('study-menu-active-cert')));
      await tester.pumpAndSettle();
      expect(find.text('Quick info'), findsNothing);
      expect(
        find.widgetWithText(PopupMenuItem<String>, 'Open quiz'),
        findsNothing,
      );
      expect(
        find.widgetWithText(PopupMenuItem<String>, 'Rename study'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(PopupMenuItem<String>, 'Delete'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Desktop sidebar collapses 240px <-> 72px with AppPreferences persistence and inline account panel stays strictly inside sidebar wall',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);

      final storage = _MemoryStorage();
      final prefs = AppPreferences(storage: storage)
        ..locale = const Locale('en');

      await tester.pumpWidget(
        _wrapApp(
          const AuthenticatedShell(
            titleKey: 'workspaceStudiesNav',
            currentPath: '/v1/studies/s1/public-questions',
            child: Text('Body content'),
          ),
          preferences: prefs,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        AuthenticatedShell.selectedSection('/v1/studies/s1/public-questions'),
        '/v1/studies',
      );

      final sidebarFinder = find.byKey(
        const ValueKey('workspace-desktop-sidebar'),
      );
      expect(tester.getRect(sidebarFinder).width, closeTo(240.0, 0.5));

      // Open account panel inline inside the expanded 240px sidebar.
      await tester.tap(find.byKey(const ValueKey('account-menu-button')));
      await tester.pumpAndSettle();

      final sidebarRect = tester.getRect(sidebarFinder);
      final panelRect = tester.getRect(
        find.byKey(const ValueKey('sidebar-account-panel')),
      );
      expect(panelRect.left, greaterThanOrEqualTo(sidebarRect.left));
      expect(panelRect.right, lessThanOrEqualTo(sidebarRect.right));
      expect(sidebarRect.right, closeTo(240.0, 0.5));

      for (final key in const ['language-en', 'language-pt', 'language-th']) {
        final rect = tester.getRect(find.byKey(ValueKey(key)));
        expect(rect.left, greaterThanOrEqualTo(sidebarRect.left));
        expect(rect.right, lessThanOrEqualTo(sidebarRect.right));
      }

      // Selected language pill uses onSecondaryContainer foreground for high contrast.
      final selectedLangBtn = tester.widget<TextButton>(
        find.byKey(const ValueKey('language-en')),
      );
      final themeScheme = Theme.of(
        tester.element(find.byKey(const ValueKey('language-en'))),
      ).colorScheme;
      expect(
        selectedLangBtn.style?.foregroundColor?.resolve(const {}),
        themeScheme.onSecondaryContainer,
      );

      // Desktop sidebar nav titles allow 2 lines so Portuguese labels do not clip.
      final navTile = tester.widget<ListTile>(
        find
            .descendant(of: sidebarFinder, matching: find.byType(ListTile))
            .first,
      );
      expect((navTile.title! as Text).maxLines, 2);

      // Collapse sidebar -> animates to 72px, closes account panel, persists state.
      await tester.tap(find.byKey(const ValueKey('sidebar-collapse-toggle')));
      await tester.pumpAndSettle();

      expect(prefs.sidebarCollapsed, isTrue);
      expect(tester.getRect(sidebarFinder).width, closeTo(72.0, 0.5));
      expect(find.byKey(const ValueKey('sidebar-account-panel')), findsNothing);

      // Verify persistence in a freshly loaded AppPreferences instance.
      final reloaded = AppPreferences(storage: storage);
      await reloaded.load();
      expect(reloaded.sidebarCollapsed, isTrue);

      // Tapping bottom avatar while collapsed expands sidebar to 240px AND opens account panel inside it.
      await tester.tap(find.byKey(const ValueKey('account-menu-button')));
      await tester.pumpAndSettle();

      expect(prefs.sidebarCollapsed, isFalse);
      expect(tester.getRect(sidebarFinder).width, closeTo(240.0, 0.5));
      final expandedPanelRect = tester.getRect(
        find.byKey(const ValueKey('sidebar-account-panel')),
      );
      expect(expandedPanelRect.right, lessThanOrEqualTo(240.0));
      expect(tester.takeException(), isNull);
    },
  );
}
