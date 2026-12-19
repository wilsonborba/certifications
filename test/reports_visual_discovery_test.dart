import 'dart:convert';
import 'dart:async';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'Reports reads tolerate34 seconds, then time out at60 and can retry',
    (t) async {
      final gates = [
        Completer<http.Response>(),
        Completer<http.Response>(),
        Completer<http.Response>(),
      ];
      var calls = 0;
      final service = StudyApiService(
        adapter: ApiAdapter(
          client: MockClient((r) {
            expectSync(r.method, 'GET');
            return gates[calls++].future;
          }),
        ),
      );
      expect(service.reportsReadTimeout, const Duration(seconds: 60));
      var completed = false;
      Object? error;
      service
          .searchProjectReports('project')
          .then<void>(
            (_) => completed = true,
            onError: (Object e) {
              error = e;
            },
          );
      await t.pump();
      await t.pump(const Duration(seconds: 34));
      expect(completed, isFalse);
      expect(error, isNull);
      final response = http.Response(
        '{"items":[],"page":1,"page_size":12,"total":0}',
        200,
      );
      gates[0].complete(response);
      await t.pump();
      await t.pump();
      expect(completed, isTrue);
      expect(error, isNull);
      service
          .searchProjectReports('project')
          .then<void>(
            (_) {},
            onError: (Object e) {
              error = e;
            },
          );
      await t.pump();
      await t.pump(const Duration(seconds: 59));
      expect(error, isNull);
      await t.pump(const Duration(seconds: 2));
      expect(error, isA<TimeoutException>());
      completed = false;
      error = null;
      service
          .searchProjectReports('project')
          .then<void>(
            (_) => completed = true,
            onError: (Object e) {
              error = e;
            },
          );
      gates[2].complete(response);
      await t.pump();
      await t.pump();
      expect(completed, isTrue);
      expect(error, isNull);
      expect(calls, 3);
      gates[1].complete(response);
      await t.pump();
    },
  );

  test(
    'ordinary viewer then project-scoped discovery uses GET without content-type or admin identity',
    () async {
      final paths = <String>[];
      final service = StudyApiService(
        adapter: ApiAdapter(
          client: MockClient((request) async {
            expect(request.method, 'GET');
            expect(request.headers.containsKey('content-type'), isFalse);
            for (final header in [
              'x-uuid',
              'x-admin-key',
              'x-reports-service-key',
            ]) {
              expect(request.headers.containsKey(header), isFalse);
            }
            paths.add(request.url.path);
            final path = request.url.path;
            if (path.endsWith('/me')) {
              return http.Response('{"user_uuid_id":"fixture-viewer"}', 200);
            }
            if (path.endsWith('/catalog')) {
              return http.Response(
                jsonEncode({
                  'items': [
                    {
                      'slug': 'certifications',
                      'name': 'Certifications',
                      'report_count': 4,
                    },
                  ],
                  'page': 1,
                  'page_size': 100,
                  'total': 1,
                }),
                200,
              );
            }
            if (path.endsWith('/templates')) {
              expect(path, endsWith('/projects/certifications/templates'));
              return http.Response('{"templates":[]}', 200);
            }
            expect(path, endsWith('/projects/certifications/reports'));
            expect(request.url.queryParameters, {
              'readable': 'true',
              'lang': 'pt-BR',
              'page': '2',
              'page_size': '12',
              'q': 'exam',
              'tier': 'real',
            });
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'project': 'certifications',
                    'slug': 'exam-catalog',
                    'title': 'Exam catalog',
                    'can_view': true,
                    'visibility': 'public',
                  },
                ],
                'page': 2,
                'page_size': 12,
                'total': 13,
              }),
              200,
            );
          }),
          csrfTokenProvider: () => null,
        ),
      );
      await service.requireReportsViewer();
      final projects = await service.reportProjects();
      expect(projects.items.single.slug, 'certifications');
      final reports = await service.searchProjectReports(
        'certifications',
        query: 'exam',
        tier: 'real',
        language: 'pt-BR',
        page: 2,
      );
      expect(reports.items.single.canView, isTrue);
      expect(reports.hasNext, isFalse);
      expect(await service.projectVisualTemplates('certifications'), isEmpty);
      expect(paths.any((path) => path.contains('/reports/picker')), isFalse);
      expect(paths.length, 4);
    },
  );
  test(
    'viewer identity absence and denied API are not empty success',
    () async {
      for (final status in [200, 401, 403, 503]) {
        final service = StudyApiService(
          adapter: ApiAdapter(
            client: MockClient((_) async => http.Response('{}', status)),
          ),
        );
        expect(
          service.requireReportsViewer(),
          throwsA(isA<StudyApiException>()),
        );
      }
    },
  );
  test(
    'filtered preview preserves full keys and authoritative labels/units',
    () async {
      const dataset = ReportDatasetPickerItem(
        project: 'project',
        report: 'report',
        datasetId: 'dataset',
        title: 'Fixture',
        canView: true,
        visibility: 'public',
      );
      final service = StudyApiService(
        adapter: ApiAdapter(
          client: MockClient((request) async {
            expect(request.method, 'GET');
            expect(request.url.queryParameters, {
              'lang': 'th',
              'limit': '1000',
              'offset': '0',
              'f.country': 'TH',
              'f.date.from': '2026-01-01',
            });
            return http.Response(
              jsonEncode({
                'dataset_id': 'dataset',
                'title': 'Fixture',
                'fields': [
                  {
                    'name': 'count',
                    'label': 'Exact count',
                    'type': 'integer',
                    'role': 'measure',
                    'unit': 'people',
                  },
                ],
                'rows': [
                  {'count': 20},
                ],
                'total_rows': 1,
                'offset': 0,
                'limit': 1000,
                'can_view': true,
              }),
              200,
            );
          }),
        ),
      );
      final page = await service.filteredReportDataset(
        dataset,
        language: 'th',
        filters: {'f.country': 'TH', 'f.date.from': '2026-01-01'},
      );
      expect(page.descriptor.fields.single.label, 'Exact count');
      expect(page.descriptor.fields.single.unit, 'people');
    },
  );
  test('report response from another project fails closed', () async {
    final service = StudyApiService(
      adapter: ApiAdapter(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'items': [
                {
                  'project': 'other',
                  'slug': 'report',
                  'title': 'Fixture',
                  'can_view': true,
                },
              ],
              'page': 1,
              'page_size': 12,
              'total': 1,
            }),
            200,
          ),
        ),
      ),
    );
    expect(service.searchProjectReports('requested'), throwsFormatException);
  });
  test('discarding a visual job uses DELETE /render_jobs/:id', () async {
    http.Request? captured;
    final service = StudyApiService(
      adapter: ApiAdapter(
        client: MockClient((request) async {
          captured = request;
          return http.Response('', 204);
        }),
        csrfTokenProvider: () => null,
      ),
    );
    await service.discardReportVisualJob('job-123');
    expect(captured?.method, 'DELETE');
    expect(captured?.url.path, '/apps/reports/v1/render_jobs/job-123');
    expect(captured?.url.queryParameters, {'confirmed': 'true'});
  });
}
