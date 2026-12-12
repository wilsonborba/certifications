import 'dart:convert';
import 'dart:async';
import 'package:certifications/domain/models/reports_discovery.dart';
import 'package:flutter/material.dart';
import 'package:certifications/domain/models/reports_preview.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'question_visual_picker_test.dart' as fixture;

class PreviewStudies extends fixture.Studies {
  PreviewStudies({this.private = false});
  final bool private;
  final gate = Completer<Uri>();
  int reads = 0;
  @override
  Future<ReportsDiscoveryPage<ReportSearchItem>> searchProjectReports(
    String project, {
    String query = '',
    String? tier,
    String language = 'en',
    int page = 1,
  }) async => ReportsDiscoveryPage(
    items: [
      ReportSearchItem(
        project: 'certifications',
        report: 'exam-catalog',
        title: 'Exam catalog',
        isRestricted: private,
        canView: true,
      ),
    ],
    page: 1,
    pageSize: 12,
    total: 1,
  );
  @override
  Future<List<ReportDatasetPickerItem>> listReportDatasets(
    ReportPickerItem report,
  ) async => [
    ReportDatasetPickerItem(
      project: 'certifications',
      report: 'exam-catalog',
      datasetId: 'counts',
      title: 'Counts',
      canView: true,
      visibility: private ? 'private' : 'public',
    ),
  ];
  @override
  Future<Uri> publicReportEmbedPreview({
    required ReportSearchItem report,
    required ReportDatasetPickerItem dataset,
    required String language,
    required String theme,
    Map<String, String> filters = const {},
    Future<void>? cancel,
  }) {
    reads++;
    return gate.future;
  }
}

void main() {
  const query = {'lang': 'th', 'theme': 'dark', 'f.region': 'North & South'};
  final source = reportsSourcePreviewUri(
    fixture.dataset,
    language: 'th',
    theme: 'dark',
    filters: {'f.region': 'North & South'},
  );
  Map<String, dynamic> descriptor() => {
    'title': 'Counts',
    'width': 800,
    'height': 480,
    'source_url': source.toString(),
    'embed_url': source
        .replace(path: '/v1/embed/certifications/exam-catalog/counts')
        .toString(),
    'html': '<script>never consumed</script>',
  };
  test(
    'official source retains exact filters without credentials or alternate origins',
    () {
      expect(source.host, 'reports.asodya.com');
      expect(source.path, '/v1/menu/certifications/exam-catalog/counts');
      expect(source.queryParameters, query);
      expect(source.userInfo, isEmpty);
      expect(
        () => reportsPreviewQuery(
          language: 'en',
          theme: 'light',
          filters: {'token': 'secret'},
        ),
        throwsFormatException,
      );
    },
  );
  test('public descriptor is scope checked; raw HTML is ignored', () {
    expect(
      validatedPublicReportsEmbedUri(
        descriptor(),
        fixture.dataset,
        query: query,
      ).path,
      '/v1/embed/certifications/exam-catalog/counts',
    );
    for (final bad in [
      'https://evil.example/v1/embed/certifications/exam-catalog/counts',
      source
          .replace(
            userInfo: 'token',
            path: '/v1/embed/certifications/exam-catalog/counts',
          )
          .toString(),
      source.replace(path: '/v1/embed/other/report/data').toString(),
      source
          .replace(
            path: '/v1/embed/certifications/exam-catalog/counts',
            queryParameters: {...query, 'token': 'secret'},
          )
          .toString(),
    ]) {
      expect(
        () => validatedPublicReportsEmbedUri(
          {...descriptor(), 'embed_url': bad},
          fixture.dataset,
          query: query,
        ),
        throwsFormatException,
      );
    }
    expect(
      () => validatedPublicReportsEmbedUri(
        {...descriptor(), 'width': 0},
        fixture.dataset,
        query: query,
      ),
      throwsFormatException,
    );
  });
  test(
    'public descriptor uses bounded ordinary GET and rejects private before a request',
    () async {
      var calls = 0;
      final service = StudyApiService(
        adapter: ApiAdapter(
          client: MockClient((r) async {
            calls++;
            expect(r.method, 'GET');
            expect(
              r.url.path,
              endsWith(
                '/projects/certifications/showcase/exam-catalog/cards/counts/embed',
              ),
            );
            expect(r.url.queryParameters, query);
            expect(r.headers.keys.any((k) => k.startsWith('x-')), isFalse);
            return http.Response(
              jsonEncode(descriptor()),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      );
      expect(
        (await service.publicReportEmbedPreview(
          report: fixture.report,
          dataset: fixture.dataset,
          language: 'th',
          theme: 'dark',
          filters: {'f.region': 'North & South'},
        )).host,
        'reports.asodya.com',
      );
      const private = ReportDatasetPickerItem(
        project: 'certifications',
        report: 'exam-catalog',
        datasetId: 'counts',
        title: 'Counts',
        canView: true,
        visibility: 'private',
      );
      await expectLater(
        service.publicReportEmbedPreview(
          report: fixture.report,
          dataset: private,
          language: 'th',
          theme: 'dark',
        ),
        throwsA(isA<StudyApiException>()),
      );
      expect(calls, 1);
    },
  );
  testWidgets(
    'source action opens official authenticated route without preparing or saving snapshot',
    (t) async {
      t.view.physicalSize = const Size(1400, 1100);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final studies = fixture.Studies(), authoring = fixture.Authoring();
      Uri? opened;
      await t.pumpWidget(
        fixture.host(
          studies,
          authoring,
          openReports: (uri) async {
            opened = uri;
            return true;
          },
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await fixture.chooseDataset(t);
      await t.ensureVisible(find.text('Open source in Reports'));
      await t.tap(find.text('Open source in Reports'));
      await t.pumpAndSettle();
      expect(opened?.path, '/v1/menu/certifications/exam-catalog/counts');
      expect(studies.attachCalls, 0);
      expect(authoring.prepares, 0);
      expect(authoring.uploads, 0);
      expect(find.text('Check compact preview'), findsOneWidget);
    },
  );
  for (final private in [false, true]) {
    testWidgets(
      'public check then explicit open; private source only ($private)',
      (t) async {
        t.view.physicalSize = const Size(1400, 1100);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final studies = PreviewStudies(private: private),
            authoring = fixture.Authoring();
        final opened = <Uri>[];
        await t.pumpWidget(
          fixture.host(
            studies,
            authoring,
            openReports: (uri) async {
              opened.add(uri);
              return true;
            },
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Open'));
        await t.pumpAndSettle();
        await fixture.chooseDataset(t);
        if (private) {
          expect(find.text('Check compact preview'), findsNothing);
          await t.ensureVisible(find.text('Open source in Reports'));
          await t.tap(find.text('Open source in Reports'));
          await t.pumpAndSettle();
          expect(
            opened.single.path,
            '/v1/menu/certifications/exam-catalog/counts',
          );
          expect(studies.reads, 0);
        } else {
          await t.ensureVisible(find.text('Check compact preview'));
          await t.tap(find.text('Check compact preview'));
          await t.pump();
          expect(studies.reads, 1);
          expect(opened, isEmpty);
          studies.gate.complete(
            Uri.parse(
              'https://reports.asodya.com/v1/embed/certifications/exam-catalog/counts?lang=en&theme=light',
            ),
          );
          await t.pumpAndSettle();
          expect(opened, isEmpty);
          await t.tap(find.text('Open compact preview'));
          await t.pumpAndSettle();
          expect(
            opened.single.path,
            '/v1/embed/certifications/exam-catalog/counts',
          );
          expect(studies.reads, 1);
        }
        expect(authoring.prepares, 0);
        expect(studies.attachCalls, 0);
      },
    );
  }
  testWidgets('closed picker ignores a late public descriptor', (t) async {
    t.view.physicalSize = const Size(1400, 1100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final studies = PreviewStudies();
    var opens = 0;
    await t.pumpWidget(
      fixture.host(
        studies,
        fixture.Authoring(),
        openReports: (_) async {
          opens++;
          return true;
        },
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    await fixture.chooseDataset(t);
    await t.ensureVisible(find.text('Check compact preview'));
    await t.tap(find.text('Check compact preview'));
    await t.pump();
    await t.pumpWidget(const SizedBox());
    await t.pump();
    studies.gate.complete(
      Uri.parse(
        'https://reports.asodya.com/v1/embed/certifications/exam-catalog/counts',
      ),
    );
    await t.pumpAndSettle();
    expect(opens, 0);
    expect(t.takeException(), isNull);
  });
}
