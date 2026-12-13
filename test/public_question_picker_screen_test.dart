import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/remote/certifications_api_client.dart';
import 'package:certifications/domain/models/public_question_catalog.dart';
import 'package:certifications/domain/services/public_question_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/public_question_picker_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _SearchCall {
  const _SearchCall({
    this.query,
    this.language,
    this.origin,
    required this.limit,
    required this.offset,
  });

  final String? query;
  final String? language;
  final String? origin;
  final int limit;
  final int offset;
}

class _FakePublicCatalogService extends PublicQuestionApiService {
  _FakePublicCatalogService({required this.allItems})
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

  final List<PublicQuestionCatalogItem> allItems;
  final calls = <_SearchCall>[];
  final reusedBatches = <List<String>>[];

  @override
  Future<PublicQuestionCatalogPage> search({
    String? query,
    String? language,
    String? origin,
    required int limit,
    required int offset,
  }) async {
    calls.add(
      _SearchCall(
        query: query,
        language: language,
        origin: origin,
        limit: limit,
        offset: offset,
      ),
    );
    final filtered = allItems.where((item) {
      if (query != null &&
          query.isNotEmpty &&
          !item.prompt.toLowerCase().contains(query.toLowerCase())) {
        return false;
      }
      if (language != null && item.language != language) return false;
      if (origin != null && item.origin != origin) return false;
      return true;
    }).toList();
    final slice = filtered.skip(offset).take(limit).toList(growable: false);
    return PublicQuestionCatalogPage(
      items: slice,
      limit: limit,
      offset: offset,
      hasMore: offset + slice.length < filtered.length,
      total: filtered.length,
    );
  }

  @override
  Future<PublicQuestionReuseResult> reuseSelected({
    required String studyId,
    required List<String> questionVersionIds,
  }) async {
    reusedBatches.add(List.of(questionVersionIds));
    return PublicQuestionReuseResult(
      quizId: 'quiz-1',
      quizVersionId: 'qv-2',
      addedCount: questionVersionIds.length,
      alreadyPresentCount: 0,
      totalQuestionCount: questionVersionIds.length,
    );
  }
}

List<PublicQuestionCatalogItem> _fixtureItems(int count) => [
  for (var i = 1; i <= count; i++)
    PublicQuestionCatalogItem(
      id: 'q-$i',
      questionVersionId: 'qv-$i',
      quizTitle: 'Public Deck ${(i % 3) + 1}',
      tags: const ['networking'],
      language: i.isEven ? 'pt-BR' : 'en',
      origin: i % 2 == 0 ? 'supplied_by_creator' : 'generated_with_cortex',
      prompt: 'Public question $i about distributed systems?',
      alternatives: const ['Option alpha', 'Option beta', 'Option gamma'],
    ),
];

Widget _app(
  Widget home, {
  Locale locale = const Locale('en'),
  bool dark = false,
}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackCupertinoLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  home: home,
);

void main() {
  testWidgets(
    'supports search, language/origin filters, multi-select across pagination, and never leaks answers',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakePublicCatalogService(allItems: _fixtureItems(28));
      bool? popResult;

      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    popResult = await Navigator.of(context).push<bool>(
                      MaterialPageRoute<bool>(
                        builder: (_) => PublicQuestionPickerScreen(
                          studyId: 'study-42',
                          studyTitle: 'Systems Exam',
                          publicQuestionService: service,
                          pageSize: 12,
                        ),
                      ),
                    );
                  },
                  child: const Text('Open picker'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open picker'));
      await tester.pumpAndSettle();

      // Privacy badge and total count are visible immediately; scroll to verify pagination.
      expect(
        find.byKey(const Key('public-picker-privacy-badge')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Answers and explanations are hidden to preserve certification',
        ),
        findsOneWidget,
      );
      expect(find.text('28 questions'), findsOneWidget);

      // Select one item on page 1.
      await tester.tap(find.byKey(const ValueKey('public-question-qv-1')));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.text('Add 1 to draft'), findsOneWidget);

      // Scroll down to pagination bar, verify range and page numbers, and go to page 2.
      final pagination = find.byKey(const Key('public-question-pagination'));
      await tester.dragUntilVisible(
        pagination,
        find.byType(Scrollable).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Showing 1-12 of 28'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('public-pagination-page-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('public-pagination-page-2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('public-pagination-page-3')),
        findsOneWidget,
      );

      final page2 = find.byKey(const ValueKey('public-pagination-page-2'));
      await tester.ensureVisible(page2);
      await tester.tap(page2);
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        pagination,
        find.byType(Scrollable).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Showing 13-24 of 28'), findsOneWidget);

      // Scroll back up to select qv-13 on page 2; selection stays across pages.
      final qv13 = find.byKey(const ValueKey('public-question-qv-13'));
      await tester.dragUntilVisible(
        qv13,
        find.byType(Scrollable).first,
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      await tester.tap(qv13);
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Add 2 to draft'), findsOneWidget);

      // Apply Language filter and Origin filter.
      final langFilter = find.byKey(
        const Key('public-question-language-filter'),
      );
      await tester.dragUntilVisible(
        langFilter,
        find.byType(Scrollable).first,
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      await tester.tap(langFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Português').last);
      await tester.pumpAndSettle();
      expect(service.calls.last.language, 'pt-BR');
      expect(service.calls.last.offset, 0);

      await tester.tap(find.byKey(const Key('public-question-origin-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Creator supplied').last);
      await tester.pumpAndSettle();
      expect(service.calls.last.origin, 'supplied_by_creator');

      // Search with debounce.
      await tester.enterText(
        find.byKey(const Key('public-question-search')),
        'question 2',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(service.calls.last.query, 'question 2');

      // Submit selected questions back to draft.
      await tester.tap(find.byKey(const Key('reuse-selected-questions')));
      await tester.pumpAndSettle();
      expect(service.reusedBatches.single, ['qv-1', 'qv-13']);
      expect(popResult, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'renders cleanly on mobile, tablet, desktop across EN/PT/TH and light/dark',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;

      final service = _FakePublicCatalogService(allItems: _fixtureItems(6));
      for (final width in [390.0, 900.0, 1360.0]) {
        for (final locale in ['en', 'pt', 'th']) {
          for (final dark in [false, true]) {
            tester.view.physicalSize = Size(width, 900);
            await tester.pumpWidget(
              _app(
                PublicQuestionPickerScreen(
                  studyId: 'study-1',
                  publicQuestionService: service,
                ),
                locale: Locale(locale),
                dark: dark,
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'width=$width locale=$locale dark=$dark',
            );
          }
        }
      }
    },
  );
}
