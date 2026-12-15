import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/presentation/components/quiz/question_visual_spec_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reports_view/reports_view.dart' as reports;

Widget _host(Widget child, {bool dark = false}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: child,
    ),
  ),
);

Map<String, dynamic> _barLikeSpec(String visual) => {
  'visual': visual,
  'title': 'Sample $visual chart',
  'fields': [
    {'name': 'stage', 'label': 'Stage', 'type': 'string', 'role': 'dimension'},
    {
      'name': 'count',
      'label': 'Count',
      'type': 'integer',
      'role': 'measure',
      'unit': 'items',
    },
  ],
  'rows': [
    {'stage': 'Alpha', 'count': 30},
    {'stage': 'Beta', 'count': 45},
    {'stage': 'Gamma', 'count': 25},
  ],
  'mapping': {
    'dimension': ['stage'],
    'measure': ['count'],
  },
  'options': <String, dynamic>{},
};

Map<String, dynamic> _multiSeriesSpec(String visual) => {
  'visual': visual,
  'title': 'Comparison $visual chart',
  'fields': [
    {
      'name': 'quarter',
      'label': 'Quarter',
      'type': 'string',
      'role': 'dimension',
    },
    {
      'name': 'region',
      'label': 'Region',
      'type': 'string',
      'role': 'dimension',
    },
    {'name': 'score', 'label': 'Score', 'type': 'float', 'role': 'measure'},
  ],
  'rows': [
    {'quarter': 'Q1', 'region': 'North', 'score': 42.5},
    {'quarter': 'Q1', 'region': 'South', 'score': 38.0},
    {'quarter': 'Q2', 'region': 'North', 'score': 51.0},
    {'quarter': 'Q2', 'region': 'South', 'score': 44.5},
  ],
  'mapping': {
    'dimension': ['quarter', 'region'],
    'measure': ['score'],
  },
  'options': <String, dynamic>{},
};

Map<String, dynamic> _diagramSpec(String visual) => {
  'visual': visual,
  'title': 'Pipeline $visual',
  'fields': [
    {'name': 'source', 'label': 'From', 'type': 'string', 'role': 'dimension'},
    {'name': 'target', 'label': 'To', 'type': 'string', 'role': 'dimension'},
  ],
  'rows': [
    {'source': 'Ingest', 'target': 'Validate'},
    {'source': 'Validate', 'target': 'Index'},
    {'source': 'Index', 'target': 'Serve'},
  ],
  'mapping': {
    'source': ['source'],
    'target': ['target'],
  },
  'options': <String, dynamic>{},
};

void main() {
  testWidgets(
    'renders hbar, bar, groupedBar, stackedBar, line, area, donut, table, layeredDag, and flowchart deterministically in light and dark themes',
    (tester) async {
      tester.view.physicalSize = const Size(960, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final specs = <String, Map<String, dynamic>>{
        'hbar': _barLikeSpec('hbar'),
        'bar': _barLikeSpec('bar'),
        'groupedBar': _multiSeriesSpec('groupedBar'),
        'stackedBar': _multiSeriesSpec('stackedBar'),
        'line': _barLikeSpec('line'),
        'area': _barLikeSpec('area'),
        'donut': _barLikeSpec('donut'),
        'table': _barLikeSpec('table'),
        'layeredDag': _diagramSpec('layeredDag'),
        'flowchart': _diagramSpec('flowchart'),
      };

      for (final dark in [false, true]) {
        for (final entry in specs.entries) {
          await tester.pumpWidget(
            _host(QuestionVisualSpecView(visualSpec: entry.value), dark: dark),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('question-visual-spec-card')),
            findsOneWidget,
            reason: '${entry.key} dark=$dark',
          );
          expect(
            find.text(entry.value['title'] as String),
            findsOneWidget,
            reason: '${entry.key} title rendered once without duplication',
          );
          if (entry.key == 'bar') {
            expect(find.byType(reports.VerticalBarChart), findsOneWidget);
          } else if (entry.key == 'hbar') {
            expect(find.byType(reports.RankingBars), findsOneWidget);
          } else if (entry.key == 'stackedBar') {
            expect(find.byType(reports.StackedBarChart), findsOneWidget);
          } else if (entry.key == 'line') {
            expect(find.byType(reports.SeriesLineChart), findsOneWidget);
          } else if (entry.key == 'donut') {
            expect(find.byType(reports.DonutChart), findsOneWidget);
          } else if (entry.key == 'table') {
            expect(find.byType(reports.DataTableView), findsOneWidget);
          } else if (entry.key == 'layeredDag' || entry.key == 'flowchart') {
            expect(find.byType(CustomPaint), findsWidgets);
          }
          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.key} dark=$dark threw exception',
          );
        }
      }
    },
  );

  testWidgets('enlarge button opens and closes full-size dialog cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host(QuestionVisualSpecView(visualSpec: _barLikeSpec('bar'))),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('visual-spec-enlarge')));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(reports.VerticalBarChart), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unexpected edge data falls back safely to DataTableView without crashing',
    (tester) async {
      final malformedNumericBar = <String, dynamic>{
        'visual': 'bar',
        'title': 'Fallback table visual',
        'fields': [
          {
            'name': 'step',
            'label': 'Step',
            'type': 'string',
            'role': 'dimension',
          },
          {
            'name': 'note',
            'label': 'Note',
            'type': 'string',
            'role': 'dimension',
          },
        ],
        'rows': [
          {'step': '1', 'note': 'Prepare'},
          {'step': '2', 'note': 'Verify'},
        ],
        'mapping': {
          'x': ['step'],
          'y': ['missing_measure'],
        },
      };

      await tester.pumpWidget(
        _host(QuestionVisualSpecView(visualSpec: malformedNumericBar)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(reports.DataTableView), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _host(
          const QuestionVisualSpecView(
            visualSpec: {'visual': 'bar', 'rows': []},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('question-visual-spec-card')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
