import 'dart:async';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/models/reports_discovery.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/question_visual_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reports_view/reports_view.dart' as reports;

class Revision implements QuestionRevision {
  @override
  String get id => 'question-1';
  @override
  String get versionId => 'version-1';
}

const project = ReportProject(
  slug: 'certifications',
  name: 'Certifications project',
  reportCount: 1,
);
const report = ReportSearchItem(
  project: 'certifications',
  report: 'exam-catalog',
  title: 'Exam catalog',
  isRestricted: false,
  canView: true,
);
const dataset = ReportDatasetPickerItem(
  project: 'certifications',
  report: 'exam-catalog',
  datasetId: 'counts',
  title: 'Counts',
  canView: true,
  visibility: 'public',
);
const bar = reports.VisualTemplate(
  templateId: 'bar',
  version: 1,
  kind: 'chart',
  visual: 'bar',
  title: 'Column chart',
  slots: [
    reports.TemplateSlot(
      slotName: 'x',
      role: 'dimension',
      acceptedTypes: ['string'],
    ),
    reports.TemplateSlot(
      slotName: 'y',
      role: 'measure',
      acceptedTypes: ['integer', 'float'],
    ),
  ],
);
reports.DatasetPage page({int total = 2, bool binding = false}) =>
    reports.DatasetPage.fromJson({
      'dataset_id': 'counts',
      'title': 'Counts',
      'fields': [
        {
          'name': 'category',
          'label': 'Category',
          'type': 'string',
          'role': 'dimension',
        },
        {
          'name': 'value',
          'label': 'Value',
          'type': 'integer',
          'role': 'measure',
          'unit': 'people',
        },
      ],
      'rows': [
        {'category': 'First', 'value': 2},
        {'category': 'Second', 'value': 5},
      ],
      'offset': 0,
      'limit': 1000,
      'total_rows': total,
      'can_view': true,
      'visibility': 'public',
      if (binding)
        'visual': {
          'template': 'bar',
          'version': 1,
          'mapping': {
            'x': ['category'],
            'y': ['value'],
          },
          'options': {},
        },
    });

class Studies extends StudyApiService {
  int viewerCalls = 0, attachCalls = 0;
  int? failure;
  int total = 2;
  bool bound = false;
  final queries = <String>[];
  final pending = <String, Completer<ReportsDiscoveryPage<ReportSearchItem>>>{};
  @override
  Future<void> requireReportsViewer() async {
    viewerCalls++;
    if (failure != null) throw StudyApiException(failure!);
  }

  @override
  Future<ReportsDiscoveryPage<ReportProject>> reportProjects({
    String language = 'en',
    int page = 1,
  }) async => const ReportsDiscoveryPage(
    items: [project],
    page: 1,
    pageSize: 100,
    total: 1,
  );
  @override
  Future<ReportsDiscoveryPage<ReportSearchItem>> searchProjectReports(
    String project, {
    String query = '',
    String? tier,
    String language = 'en',
    int page = 1,
  }) async {
    queries.add(query);
    return pending[query]?.future ??
        ReportsDiscoveryPage(
          items: query == 'none' ? [] : [report],
          page: page,
          pageSize: 12,
          total: query == 'none' ? 0 : 1,
        );
  }

  @override
  Future<List<ReportDatasetPickerItem>> listReportDatasets(
    ReportPickerItem report,
  ) async => [dataset];
  @override
  Future<reports.DatasetPage> getReportDatasetPage(
    ReportDatasetPickerItem dataset, {
    String language = 'en',
  }) async => page(total: total, binding: bound);
  @override
  Future<List<reports.VisualTemplate>> projectVisualTemplates(
    String project, {
    String language = 'en',
  }) async => [bar];
  @override
  Future<Study> get(String id) async => Study.fromJson({
    'study': {'id': id},
    'sources': [],
  });
  @override
  Future<StudySource> attachReportDataset({
    required String studyId,
    required ReportDatasetPickerItem dataset,
  }) async {
    attachCalls++;
    return StudySource.fromJson({
      'id': 'source-1',
      'source_kind': 'report',
      'status': 'ready',
      'selection_kind': 'all',
      'selection_spec': '',
      'external_ref': dataset.externalRef,
    });
  }

  @override
  Future<void> discardReportVisualJob(String id) async {}
}

class Authoring extends QuestionAuthoringService {
  int prepares = 0, uploads = 0;
  List<int>? bytes;
  ReportRenderSource? source;
  @override
  Future<PreparedQuestionVisualJob> prepareVisualJob({
    required String studyId,
    required QuestionRevision question,
    required String templateId,
    required int templateVersion,
    required Map<String, List<String>> mapping,
    required Map<String, dynamic> config,
    required ReportRenderSource source,
  }) async {
    prepares++;
    this.source = source;
    return PreparedQuestionVisualJob(
      questionId: question.id,
      questionVersionId: question.versionId,
      jobId: 'job-1',
      templateId: templateId,
      templateVersion: templateVersion,
      width: 800,
      height: 480,
      scale: 2,
      expiresAt: 9999999999,
      rows: const [
        {'category': 'First', 'value': 20},
        {'category': 'Second', 'value': 50},
      ],
      fields: const [
        {
          'name': 'category',
          'label': 'Server category',
          'type': 'string',
          'role': 'dimension',
        },
        {
          'name': 'value',
          'label': 'Server value',
          'type': 'float',
          'role': 'measure',
          'unit': 'people',
        },
      ],
      mapping: mapping,
      config: config,
    );
  }

  @override
  Future<QuestionVisual> uploadVisual({
    required String studyId,
    required QuestionRevision question,
    required PreparedQuestionVisualJob job,
    required List<int> pngBytes,
  }) async {
    uploads++;
    bytes = pngBytes;
    return const QuestionVisual(
      id: 'visual-1',
      mimeType: 'image/png',
      createdAt: 1,
    );
  }
}

Widget host(
  Studies studies,
  Authoring authoring, {
  Locale locale = const Locale('en'),
  double scale = 1,
  Future<bool> Function(Uri)? openReports,
}) => MaterialApp(
  theme: AppTheme.light(),
  locale: locale,
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackCupertinoLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => showDialog<bool>(
          context: context,
          builder: (_) => QuestionVisualDialog(
            studyId: 'study-1',
            question: Revision(),
            authoring: authoring,
            studies: studies,
            openReports: openReports,
          ),
        ),
        child: const Text('Open'),
      ),
    ),
  ),
);
Future<void> chooseDataset(WidgetTester tester) async {
  await tester.tap(find.text('Certifications project'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Exam catalog'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.byType(DropdownButtonFormField<ReportDatasetPickerItem>),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Counts').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'dataset without a binding becomes a validated preview and real PNG after explicit choice/save',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final studies = Studies(), authoring = Authoring();
      await tester.pumpWidget(host(studies, authoring));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await chooseDataset(tester);
      expect(authoring.prepares, 0);
      expect(studies.attachCalls, 0);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save visual to question'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(
        find.byType(DropdownButtonFormField<reports.VisualTemplate>),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Column chart · v1').last);
      await tester.pumpAndSettle();
      expect(find.byType(reports.VerticalBarChart), findsOneWidget);
      await tester.tap(find.text('Save visual to question'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final chart = tester.widget<reports.VerticalBarChart>(
        find.byType(reports.VerticalBarChart),
      );
      expect(chart.page.rows.first['value'], 20);
      expect(chart.page.descriptor.fields.last.label, 'Server value');
      await tester.pump(const Duration(seconds: 2));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(studies.attachCalls, 1);
      expect(authoring.prepares, 1);
      expect(authoring.uploads, 1);
      expect(authoring.bytes!.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(authoring.source!.toJson(), {
        'project': 'certifications',
        'report': 'exam-catalog',
        'dataset': 'counts',
        'lang': 'en',
      });
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'search Enter/clear and latest result wins never replace a newer query',
    (tester) async {
      final studies = Studies(), authoring = Authoring();
      await tester.pumpWidget(host(studies, authoring));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Certifications project'));
      await tester.pumpAndSettle();
      studies.pending['old'] = Completer();
      studies.pending['new'] = Completer();
      await tester.enterText(
        find.byKey(const ValueKey('reports-visual-search')),
        'old',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 34));
      expect(find.text('Exam catalog'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('reports-visual-search')),
            )
            .enabled,
        isTrue,
      );
      await tester.enterText(
        find.byKey(const ValueKey('reports-visual-search')),
        'new',
      );
      await tester.pump(const Duration(milliseconds: 400));
      studies.pending['new']!.complete(
        const ReportsDiscoveryPage(items: [], page: 1, pageSize: 12, total: 0),
      );
      await tester.pumpAndSettle();
      studies.pending['old']!.complete(
        const ReportsDiscoveryPage(
          items: [report],
          page: 1,
          pageSize: 12,
          total: 1,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('No matching reports. Change the search or data filter.'),
        findsOneWidget,
      );
      expect(find.text('Exam catalog'), findsNothing);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('Exam catalog'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final width in [320.0, 800.0, 1440.0]) {
    testWidgets(
      'picker at $width has readable independent panes and no overflow',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(host(Studies(), Authoring(), scale: 1.5));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Certifications project'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Exam catalog'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  for (final language in ['pt', 'th']) {
    testWidgets(
      '$language picker remains usable on a narrow enlarged-text screen',
      (tester) async {
        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final locale = Locale(language);
        await tester.pumpWidget(
          host(Studies(), Authoring(), locale: locale, scale: 1.5),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await chooseDataset(tester);
        expect(
          find.text(AppLocalizations(locale).text('questionVisualTitle')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'denied viewer is distinct from an empty search and has no Save',
    (tester) async {
      await tester.pumpWidget(host(Studies()..failure = 403, Authoring()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        find.text('You cannot access these Reports with this session.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save visual to question'),
            )
            .onPressed,
        isNull,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
