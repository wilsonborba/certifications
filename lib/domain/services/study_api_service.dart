import 'package:certifications/domain/models/reports_discovery.dart';
import 'package:certifications/domain/models/reports_preview.dart';
import 'dart:convert';
import 'package:certifications/core/settings.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/models/quiz.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/models/study_selection.dart';
import 'package:http_parser/http_parser.dart';
import 'package:reports_view/reports_view.dart' as reports;

class StudyApiException implements Exception {
  const StudyApiException(
    this.statusCode, {
    this.message,
    this.requestId,
    this.code,
  });
  final int statusCode;
  final String? message;
  final String? requestId;
  final String? code;

  @override
  String toString() =>
      'StudyApiException(statusCode: $statusCode, message: $message, requestId: $requestId)';
}

class StudyApiService {
  StudyApiService({
    ApiAdapter? adapter,
    this.reportsReadTimeout = const Duration(seconds: 60),
  }) : _adapter =
           adapter ??
           ApiAdapter(defaultHeaders: const {'Accept': 'application/json'});
  final ApiAdapter _adapter;

  /// Reports dataset/discovery reads can legitimately exceed thirty seconds.
  /// Identity, ordinary study reads and mutation budgets remain unchanged.
  final Duration reportsReadTimeout;
  String get _base =>
      '${app_settings.ASODYA_API_URL}/apps/certifications/v1/studies';
  String get _reportsBase => '${app_settings.ASODYA_API_URL}/apps/reports/v1';

  /// The Reports viewer gate uses the same ordinary gateway session.
  Future<void> requireReportsViewer() async {
    final data = _data(
      await _adapter
          .get(Uri.parse('$_reportsBase/me'))
          .timeout(const Duration(seconds: 15)),
    );
    if (data['user_uuid_id'] is! String ||
        (data['user_uuid_id'] as String).isEmpty) {
      throw const StudyApiException(401);
    }
  }

  Future<ReportsDiscoveryPage<ReportProject>> reportProjects({
    String language = 'en',
    int page = 1,
  }) async => ReportsDiscoveryPage.fromJson(
    _data(
      await _adapter
          .get(
            Uri.parse('$_reportsBase/catalog').replace(
              queryParameters: {
                'lang': language,
                'page': '$page',
                'page_size': '100',
              },
            ),
          )
          .timeout(reportsReadTimeout),
    ),
    ReportProject.fromJson,
  );

  Future<ReportsDiscoveryPage<ReportSearchItem>> searchProjectReports(
    String project, {
    String query = '',
    String? tier,
    String language = 'en',
    int page = 1,
  }) async {
    final data = _data(
      await _adapter
          .get(
            Uri.parse(
              '$_reportsBase/projects/${Uri.encodeComponent(project)}/reports',
            ).replace(
              queryParameters: {
                'readable': 'true',
                'lang': language,
                'page': '$page',
                'page_size': '12',
                if (query.trim().isNotEmpty) 'q': query.trim(),
                if (tier != null) 'tier': tier,
              },
            ),
          )
          .timeout(reportsReadTimeout),
    );
    final result = ReportsDiscoveryPage<ReportSearchItem>.fromJson(
      data,
      ReportSearchItem.fromJson,
    );
    if (result.page != page ||
        result.items.any((item) => item.project != project)) {
      throw const FormatException('Reports search scope changed');
    }
    return result;
  }

  Future<Uri> publicReportEmbedPreview({
    required ReportSearchItem report,
    required ReportDatasetPickerItem dataset,
    required String language,
    required String theme,
    Map<String, String> filters = const {},
    Future<void>? cancel,
  }) async {
    if (!report.canView ||
        report.isRestricted ||
        !dataset.canView ||
        dataset.visibility != 'public' ||
        report.project != dataset.project ||
        report.report != dataset.report) {
      throw const StudyApiException(403);
    }
    final query = reportsPreviewQuery(
      language: language,
      theme: theme,
      filters: filters,
    );
    final uri = Uri.parse(
      '$_reportsBase/projects/${Uri.encodeComponent(dataset.project)}/showcase/${Uri.encodeComponent(dataset.report)}/cards/${Uri.encodeComponent(dataset.datasetId)}/embed',
    ).replace(queryParameters: query);
    final response = await _adapter.getBoundedBytes(
      uri,
      maxBytes: 1024 * 1024,
      timeout: reportsReadTimeout,
      headers: const {'Accept': 'application/json'},
      cancel: cancel,
    );
    return validatedPublicReportsEmbedUri(
      _data(response),
      dataset,
      query: query,
    );
  }

  Future<List<reports.VisualTemplate>> projectVisualTemplates(
    String project, {
    String language = 'en',
  }) async {
    final data = _data(
      await _adapter
          .get(
            Uri.parse(
              '$_reportsBase/projects/${Uri.encodeComponent(project)}/templates',
            ).replace(queryParameters: {'lang': language}),
          )
          .timeout(reportsReadTimeout),
    );
    final items = data['templates'];
    if (items is! List || items.any((item) => item is! Map)) {
      throw const FormatException('Invalid project templates');
    }
    return items
        .map(
          (item) => reports.VisualTemplate.fromJson(
            (item as Map).cast<String, dynamic>(),
          ),
        )
        .where((item) => item.templateId.isNotEmpty && item.version > 0)
        .toList(growable: false);
  }

  Future<reports.DatasetPage> filteredReportDataset(
    ReportDatasetPickerItem dataset, {
    String language = 'en',
    Map<String, String> filters = const {},
  }) async {
    if (filters.isEmpty) {
      return getReportDatasetPage(
        dataset,
        language: language,
      ).timeout(reportsReadTimeout);
    }
    if (!dataset.canView ||
        filters.length > 32 ||
        filters.entries.any(
          (entry) =>
              !entry.key.startsWith('f.') ||
              entry.key.length > 128 ||
              entry.value.length > 256,
        )) {
      throw const StudyApiException(403);
    }
    final page = reports.DatasetPage.fromJson(
      _data(
        await _adapter
            .get(
              Uri.parse(
                '$_reportsBase/projects/${Uri.encodeComponent(dataset.project)}'
                '/reports/${Uri.encodeComponent(dataset.report)}/datasets/${Uri.encodeComponent(dataset.datasetId)}',
              ).replace(
                queryParameters: {
                  'lang': language,
                  'limit': '1000',
                  'offset': '0',
                  ...filters,
                },
              ),
            )
            .timeout(reportsReadTimeout),
      ),
    );
    if (page.descriptor.datasetId != dataset.datasetId ||
        !page.descriptor.canView ||
        page.rows.length > page.limit ||
        page.totalRows < page.rows.length) {
      throw const FormatException('Invalid filtered Reports page');
    }
    return page;
  }

  /// Discards only this viewer's temporary visual job, never global cleanup.
  Future<void> discardReportVisualJob(String jobId) async {
    final response = await _adapter
        .delete(
          Uri.parse(
            '$_reportsBase/render_jobs/${Uri.encodeComponent(jobId)}',
          ).replace(queryParameters: {'confirmed': 'true'}),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 404 &&
        (response.statusCode < 200 || response.statusCode >= 300)) {
      throw _parseException(response);
    }
  }

  Future<List<Study>> list() async {
    final response = await _adapter.get(Uri.parse(_base));
    return _list(response.body, response.statusCode);
  }

  Future<Study> create(String name) async {
    final response = await _adapter.post(
      Uri.parse(_base),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'title': name}),
    );
    final summary = _study(response);
    try {
      return await get(summary.id);
    } catch (_) {
      // A successful create already supplies the durable draft identity.
      // Detail quota and source data remain unavailable until a later read.
      return summary;
    }
  }

  Future<Study> get(String id) async =>
      _study(await _adapter.get(Uri.parse('$_base/$id')));

  Future<Study> adoptDraft(
    String id, {
    required String? expectedQuizVersionId,
  }) async {
    _data(
      await _adapter.post(
        Uri.parse('$_base/$id/draft-adoption'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'expected_quiz_version_id': expectedQuizVersionId}),
      ),
    );
    return get(id);
  }

  Future<Study> finalizeQuiz(
    String id, {
    required String expectedQuizVersionId,
  }) async {
    _data(
      await _adapter.post(
        Uri.parse('$_base/$id/finalization'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'expected_quiz_version_id': expectedQuizVersionId}),
      ),
    );
    return get(id);
  }

  /// Lists only Reports entries the authenticated caller may read.
  Future<List<ReportPickerItem>> listReports() async {
    final response = await _adapter.get(
      Uri.parse(
        '${app_settings.ASODYA_API_URL}/apps/certifications/v1/reports/picker',
      ),
    );
    return _pickerItems(response).map(ReportPickerItem.fromJson).toList();
  }

  Future<List<ReportDatasetPickerItem>> listReportDatasets(
    ReportPickerItem report,
  ) async {
    final uri =
        Uri.parse(
          '${app_settings.ASODYA_API_URL}/apps/certifications/v1/reports/picker',
        ).replace(
          queryParameters: {'project': report.project, 'report': report.report},
        );
    final response = await _adapter.get(uri);
    return _pickerItems(response)
        .map(ReportDatasetPickerItem.fromJson)
        .where((dataset) => dataset.canView)
        .toList();
  }

  /// Loads the authorized dataset page used by the existing Reports renderer.
  /// This is caller-scoped Reports data; callers must not substitute picker
  /// descriptors or cached rows when preparing a question visual.
  Future<reports.DatasetPage> getReportDatasetPage(
    ReportDatasetPickerItem dataset, {
    String language = 'en',
  }) async {
    if (!dataset.canView) {
      throw const StudyApiException(
        403,
        message: 'Report dataset is not readable',
      );
    }
    final uri =
        Uri.parse(
          '$_reportsBase/projects/${Uri.encodeComponent(dataset.project)}'
          '/reports/${Uri.encodeComponent(dataset.report)}'
          '/datasets/${Uri.encodeComponent(dataset.datasetId)}',
        ).replace(
          queryParameters: {'limit': '1000', 'offset': '0', 'lang': language},
        );
    final page = reports.DatasetPage.fromJson(
      _data(await _adapter.get(uri).timeout(reportsReadTimeout)),
    );
    if (page.descriptor.datasetId != dataset.datasetId ||
        !page.descriptor.canView ||
        page.rows.length > page.limit ||
        page.totalRows < page.rows.length) {
      throw const FormatException('Invalid authorized Reports dataset page');
    }
    return page;
  }

  /// Reads immutable published template versions from the existing Reports
  /// catalog. The version on the returned item is sent unchanged to prepare.
  Future<List<reports.VisualTemplate>> listReportVisualTemplates({
    String language = 'en',
  }) async {
    final response = await _adapter
        .get(
          Uri.parse(
            '$_reportsBase/templates',
          ).replace(queryParameters: {'lang': language}),
        )
        .timeout(reportsReadTimeout);
    final payload = _data(response);
    final items = payload['templates'];
    if (items is! List || items.any((item) => item is! Map)) {
      throw const FormatException('Reports template response is invalid');
    }
    return items
        .map(
          (item) => reports.VisualTemplate.fromJson(
            (item as Map).cast<String, dynamic>(),
          ),
        )
        .where(
          (template) => template.templateId.isNotEmpty && template.version > 0,
        )
        .toList(growable: false);
  }

  /// Attaches one all-only Reports dataset to the prepared study. Reports
  /// rechecks caller access and visibility; the browser supplies no identity
  /// or FSM authority fields.
  Future<StudySource> attachReportDataset({
    required String studyId,
    required ReportDatasetPickerItem dataset,
  }) async {
    if (!dataset.canView) {
      throw const StudyApiException(
        403,
        message: 'Report dataset is not readable',
      );
    }
    final response = await _adapter.post(
      Uri.parse('$_base/$studyId/sources'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'kind': 'report',
        'filename': dataset.title,
        'external_ref': dataset.externalRef,
        'is_restricted': false,
      }),
    );
    final source = StudySource.fromJson(_data(response));
    if (source.id.isEmpty ||
        source.sourceKind != 'report' ||
        source.selectionKind != 'all' ||
        source.selectionSpec.isNotEmpty ||
        source.externalRef != dataset.externalRef) {
      throw const FormatException('Invalid attached Reports source response');
    }
    return source;
  }

  /// Renames a study using the Rust API's title field.
  Future<Study> rename(String studyId, String name) async => _study(
    await _adapter.patch(
      Uri.parse('$_base/$studyId'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'title': name}),
    ),
  );

  Future<void> delete(String studyId) async {
    final response = await _adapter.delete(Uri.parse('$_base/$studyId'));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StudyApiException(response.statusCode);
    }
  }

  Future<StudySource> upload({
    required String studyId,
    required String filename,
    required List<int> bytes,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    final isText = const {
      'text/plain',
      'text/markdown',
      'text/csv',
    }.contains(mimeType.toLowerCase().split(';').first.trim());
    final response = isText
        ? await _adapter.postJsonWithProgress(
            url: Uri.parse('$_base/$studyId/sources'),
            body: {
              'filename': filename,
              'mime_type': mimeType,
              'content_text': StudySelection.normalizeText(utf8.decode(bytes)),
            },
            onProgress: onProgress,
          )
        : await _adapter.postMultipart(
            url: Uri.parse('$_base/$studyId/sources'),
            fields: {'filename': filename, 'mime_type': mimeType},
            files: [
              MultipartFileData(
                field: 'file',
                bytes: bytes,
                filename: filename,
                contentType: MediaType.parse(mimeType),
              ),
            ],
            onProgress: onProgress,
          );
    return StudySource.fromJson(_data(response));
  }

  Future<StudySource> select({
    required String studyId,
    required String sourceId,
    required String kind,
    required String spec,
  }) async => StudySource.fromJson(
    _data(
      await _adapter.patch(
        Uri.parse('$_base/$studyId/sources/$sourceId/selection'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'kind': kind, 'spec': spec}),
      ),
    ),
  );

  Future<StudySource> getSource(String studyId, String sourceId) async =>
      StudySource.fromJson(
        _data(
          await _adapter.get(Uri.parse('$_base/$studyId/sources/$sourceId')),
        ),
      );

  Future<StudySourcePreview> previewSource(
    String studyId,
    String sourceId,
  ) async => StudySourcePreview.fromJson(
    _data(
      await _adapter.get(
        Uri.parse('$_base/$studyId/sources/$sourceId/preview'),
      ),
    ),
  );

  Future<void> streamAnalysis(
    String studyId, {
    required void Function(StudyAnalysisEvent event) onEvent,
    Future<void>? abortTrigger,
  }) async {
    final response = await _adapter.postEventStream(
      url: Uri.parse('$_base/$studyId/analysis/stream'),
      abortTrigger: abortTrigger,
      maxResponseBytes: 1024 * 1024,
      terminalEvent: 'complete',
      onEvent: (name, data) {
        final decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) {
          onEvent(StudyAnalysisEvent(name, decoded));
        }
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _parseException(response);
    }
  }

  Future<void> deleteSource(String studyId, String sourceId) async {
    final response = await _adapter.delete(
      Uri.parse('$_base/$studyId/sources/$sourceId'),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StudyApiException(response.statusCode);
    }
  }

  Future<void> deleteStudy(String studyId) async {
    final response = await _adapter.delete(Uri.parse('$_base/$studyId'));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StudyApiException(response.statusCode);
    }
  }

  Future<List<StudyQuestion>> generateQuestions({
    required String studyId,
    required String difficulty,
    required String idempotencyKey,
    required bool useWeb,

    /// Number of questions to generate, 1-20.
    int questionCount = 10,
  }) async {
    final response = await _adapter.post(
      Uri.parse('$_base/$studyId/questions/generate'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'difficulty': difficulty,
        'idempotency_key': idempotencyKey,
        'use_web': useWeb,
        'question_count': questionCount,
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StudyApiException(response.statusCode);
    }
    return ((jsonDecode(response.body) as Map<String, dynamic>)['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(StudyQuestion.fromJson)
        .toList();
  }

  Future<List<StudyQuestion>> getQuestions(String studyId) async {
    final response = await _adapter.get(Uri.parse('$_base/$studyId/questions'));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StudyApiException(response.statusCode);
    }
    return ((jsonDecode(response.body) as Map<String, dynamic>)['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(StudyQuestion.fromJson)
        .toList();
  }

  /// Grades a full set of answers server-side (the client never has the
  /// correct answers ahead of this call) and returns the score plus a
  /// per-question breakdown.
  Future<QuizGradeResult> submitAnswers({
    required String studyId,
    required Map<String, int> answers,
  }) async {
    final response = await _adapter.post(
      Uri.parse('$_base/$studyId/questions/submit'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'answers': [
          for (final entry in answers.entries)
            {'question_id': entry.key, 'choice_index': entry.value},
        ],
      }),
    );
    return QuizGradeResult.fromJson(_data(response));
  }

  /// Polled by the wizard's loading screen while [generateQuestions] is
  /// in flight to show real progress (questions generated so far, out of
  /// how many chunks of source material) instead of a static spinner.
  Future<GenerationProgress> getGenerationProgress(String studyId) async {
    final response = await _adapter.get(
      Uri.parse('$_base/$studyId/questions/progress'),
    );
    return GenerationProgress.fromJson(_data(response));
  }

  String diagramUrl(String studyId, String questionId) =>
      '$_base/$studyId/questions/$questionId/visual';

  StudyApiException _parseException(dynamic response) {
    String? message;
    String? requestId;
    String? code;
    try {
      if (response.headers != null) {
        requestId =
            response.headers['x-request-id'] ??
            response.headers['X-Request-ID'];
      }
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        code = error is String
            ? error
            : error is Map
            ? error['code'] as String?
            : null;
        message =
            decoded['detail']?.toString() ?? decoded['message']?.toString();
        requestId = decoded['request_id']?.toString() ?? requestId;
      }
    } catch (_) {}
    return StudyApiException(
      response.statusCode,
      message: message,
      requestId: requestId,
      code: code,
    );
  }

  Study _study(dynamic response) => Study.fromJson(_data(response));
  List<Study> _list(String body, int code) {
    if (code < 200 || code >= 300) throw StudyApiException(code);
    final payload = jsonDecode(body) as Map<String, dynamic>;
    final items = payload['items'] ?? payload['data'];
    if (items is! List) {
      throw const FormatException('Studies response is missing items');
    }
    return items.cast<Map<String, dynamic>>().map(Study.fromJson).toList();
  }

  Map<String, dynamic> _data(dynamic response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _parseException(response);
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object response');
    }
    final data = decoded['data'];
    if (data is Map<String, dynamic>) return data;
    return decoded;
  }

  List<Map<String, dynamic>> _pickerItems(dynamic response) {
    final data = _data(response);
    final items = data['items'];
    if (items is! List || items.any((item) => item is! Map)) {
      throw const FormatException('Reports picker response is missing items');
    }
    return items.map((item) => (item as Map).cast<String, dynamic>()).toList();
  }
}
