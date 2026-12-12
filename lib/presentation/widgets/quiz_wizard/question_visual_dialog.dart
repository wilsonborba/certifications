import 'package:certifications/presentation/components/quiz/reports_table_snapshot.dart';
import 'dart:async';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'dart:typed_data';
import 'package:certifications/domain/models/reports_discovery.dart';
import 'package:certifications/domain/models/report_visual_selection.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:certifications/domain/models/reports_preview.dart';
import 'package:flutter/rendering.dart';
import 'package:reports_view/reports_view.dart' as reports;
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';

class QuestionVisualDialog extends StatefulWidget {
  const QuestionVisualDialog({
    super.key,
    required this.studyId,
    required this.question,
    required this.authoring,
    required this.studies,
    this.openReports,
  });

  final String studyId;
  final QuestionRevision question;
  final QuestionAuthoringService authoring;
  final StudyApiService studies;
  final Future<bool> Function(Uri)? openReports;

  @override
  State<QuestionVisualDialog> createState() => QuestionVisualDialogState();
}

class QuestionVisualDialogState extends State<QuestionVisualDialog> {
  final _previewKey = GlobalKey();
  final _search = TextEditingController();
  Timer? _debounce;
  int _epoch = 0;
  int _previewEpoch = 0;
  Uri? _validatedCompactUri;
  Uri? _validatedSourceUri;
  bool _openingReports = false;
  Completer<void>? _previewCancel;
  List<ReportProject> _projects = const [];
  int _projectPage = 1;
  bool _moreProjects = false;
  ReportProject? _project;
  ReportsDiscoveryPage<ReportSearchItem>? _results;
  List<ReportDatasetPickerItem> _datasets = const [];
  List<reports.VisualTemplate> _templates = const [];
  ReportSearchItem? _report;
  ReportDatasetPickerItem? _dataset;
  reports.DatasetPage? _page;
  reports.VisualTemplate? _template;
  reports.CardVisualBinding? _binding;
  final Map<String, String> _filters = {};
  String? _tier;
  bool _filtersDirty = false;
  PreparedQuestionVisualJob? _pendingVisualJob;
  Uint8List? _pendingVisualPng;
  bool _loading = true;
  bool _saving = false;
  bool _denied = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _discardPendingVisualUpload();
    _search.dispose();
    super.dispose();
  }

  String get _language {
    final language = Localizations.localeOf(context).languageCode;
    return language == 'pt' ? 'pt-BR' : language;
  }

  bool _current(int epoch) => mounted && epoch == _epoch;
  void _failure(Object error) {
    final status = error is StudyApiException
        ? error.statusCode
        : error is QuestionAuthoringException
        ? error.statusCode
        : null;
    if (status == 401) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          NavigationService.requireSignIn(
            '/v1/studies/${Uri.encodeComponent(widget.studyId)}/questions',
          );
        }
      });
    }
    _denied = status == 401 || status == 403;
    _error = context.tr(
      _denied ? 'reportsVisualDenied' : 'questionVisualLoadError',
    );
  }

  Future<void> _loadProjects({bool more = false}) async {
    final epoch = ++_epoch;
    setState(() {
      _loading = true;
      _error = null;
      _denied = false;
    });
    try {
      await widget.studies.requireReportsViewer();
      final page = await widget.studies.reportProjects(
        page: more ? _projectPage + 1 : 1,
        language: _language,
      );
      if (!_current(epoch)) return;
      setState(() {
        _projects = more ? [..._projects, ...page.items] : page.items;
        _projectPage = page.page;
        _moreProjects = page.hasNext;
      });
    } catch (error) {
      if (_current(epoch)) setState(() => _failure(error));
    } finally {
      if (_current(epoch)) setState(() => _loading = false);
    }
  }

  Future<void> _searchReports({int page = 1}) async {
    final project = _project;
    if (project == null) {
      setState(() {});
      return;
    }
    _debounce?.cancel();
    final epoch = ++_epoch;
    setState(() {
      _loading = true;
      _results = null;
      _error = null;
      _denied = false;
    });
    try {
      final result = await widget.studies.searchProjectReports(
        project.slug,
        query: _search.text,
        tier: _tier,
        language: _language,
        page: page,
      );
      if (_current(epoch)) setState(() => _results = result);
    } catch (error) {
      if (_current(epoch)) setState(() => _failure(error));
    } finally {
      if (_current(epoch)) setState(() => _loading = false);
    }
  }

  void _queryChanged(String _) {
    // Invalidate a slow previous response immediately, before debounce fires.
    _epoch++;
    _debounce?.cancel();
    if (_project == null) {
      setState(() {});
      return;
    }
    _discardPendingVisualUpload();
    setState(() {
      _results = null;
      _loading = true;
      _error = null;
      _denied = false;
      _report = null;
      _datasets = [];
      _dataset = null;
      _page = null;
      _template = null;
      _binding = null;
      _filters.clear();
    });
    _debounce = Timer(const Duration(milliseconds: 350), _searchReports);
  }

  void _selectProject(ReportProject project) {
    _discardPendingVisualUpload();
    _search.clear();
    setState(() {
      _project = project;
      _results = null;
      _report = null;
      _dataset = null;
      _datasets = [];
      _page = null;
      _template = null;
      _binding = null;
      _filters.clear();
    });
    _searchReports();
  }

  Future<void> _selectReport(ReportSearchItem report) async {
    if (!report.canView) return;
    _discardPendingVisualUpload();
    final epoch = ++_epoch;
    setState(() {
      _report = report;
      _datasets = [];
      _dataset = null;
      _page = null;
      _template = null;
      _binding = null;
      _filters.clear();
      _loading = true;
      _error = null;
      _denied = false;
    });
    try {
      final datasets = await widget.studies
          .listReportDatasets(report)
          .timeout(widget.studies.reportsReadTimeout);
      if (_current(epoch)) setState(() => _datasets = datasets);
    } catch (error) {
      if (_current(epoch)) setState(() => _failure(error));
    } finally {
      if (_current(epoch)) setState(() => _loading = false);
    }
  }

  Future<void> _selectDataset(
    ReportDatasetPickerItem dataset, {
    bool preservePendingUpload = false,
    bool applyFilters = false,
  }) async {
    if (!preservePendingUpload) _discardPendingVisualUpload();
    if (!applyFilters) {
      _filters.clear();
      _filtersDirty = false;
    }
    final epoch = ++_epoch;
    setState(() {
      _dataset = dataset;
      _loading = true;
      _error = null;
      _denied = false;
    });
    try {
      final values = await Future.wait<Object>([
        widget.studies.filteredReportDataset(
          dataset,
          language: _language,
          filters: Map.of(_filters),
        ),
        widget.studies.projectVisualTemplates(
          dataset.project,
          language: _language,
        ),
      ]);
      if (!_current(epoch)) return;
      final page = values[0] as reports.DatasetPage;
      final templates = values[1] as List<reports.VisualTemplate>;
      final binding = applyFilters ? _binding : page.visual;
      final matches = templates.where(
        (item) =>
            item.templateId == binding?.template &&
            item.version == binding?.version,
      );
      setState(() {
        _page = page;
        _templates = templates;
        _filtersDirty = false;
        _template = matches.length == 1 ? matches.single : null;
        _binding = _template == null ? null : binding;
      });
    } catch (error) {
      if (_current(epoch)) setState(() => _failure(error));
    } finally {
      if (_current(epoch)) setState(() => _loading = false);
    }
  }

  void _showPreview() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final preview = _previewKey.currentContext;
      if (mounted && preview != null) {
        Scrollable.ensureVisible(
          preview,
          duration: const Duration(milliseconds: 250),
          alignment: .5,
        );
      }
    });
  }

  void _selectTemplate(reports.VisualTemplate? template) {
    if (template == null || _page == null) return;
    _discardPendingVisualUpload();
    setState(() {
      _template = template;
      _binding = ReportVisualSelection.initial(template, _page!.descriptor);
    });
    _showPreview();
  }

  Future<void> _ensureSource(ReportDatasetPickerItem dataset) async {
    final study = await widget.studies
        .get(widget.studyId)
        .timeout(const Duration(seconds: 15));
    final linked = study.sources.any(
      (source) =>
          source.sourceKind == 'report' &&
          source.externalRef == dataset.externalRef &&
          source.status == 'ready' &&
          source.selectionKind == 'all' &&
          source.selectionSpec.isEmpty,
    );
    if (!linked) {
      await widget.studies
          .attachReportDataset(studyId: widget.studyId, dataset: dataset)
          .timeout(const Duration(seconds: 30));
    }
  }

  reports.DatasetPage? get _effectivePage {
    final page = _page, job = _pendingVisualJob;
    return page == null || job == null ? page : _preparedPage(page, job);
  }

  bool get _canRender {
    final page = _effectivePage;
    final template = _template;
    final binding = _binding;
    return !_filtersDirty &&
        page != null &&
        page.rows.isNotEmpty &&
        page.rows.length == page.totalRows &&
        template != null &&
        ReportVisualSelection.supported(template) &&
        !_tableTooLong &&
        binding != null &&
        ReportVisualSelection.fitsSnapshot(page, template, binding) &&
        ReportVisualSelection.validOptions(template, binding) &&
        reports.TemplateValidator.validate(
          template,
          binding,
          page.descriptor,
        ).isValid;
  }

  bool get _tableTooLong {
    final original = _effectivePage, template = _template, binding = _binding;
    if (original == null || template == null || binding == null) return false;
    final page = ReportVisualSelection.project(original, template, binding);
    final visual = template.visual == 'auto'
        ? reports.VisualChooser.auto(page)
        : reports.VisualChooser.visualFromName(template.visual);
    // A fixed exam image must contain the whole displayed table, not a
    // scroll viewport or a first page disguised as the full dataset.
    return visual == reports.Visual.table &&
        (_binding == null ||
            !ReportsTableSnapshot.fits(context, page, _binding!));
  }

  Future<void> _openReports({bool compact = false}) async {
    final dataset = _dataset, report = _report;
    if (dataset == null ||
        report == null ||
        !dataset.canView ||
        _page == null ||
        _loading ||
        _filtersDirty ||
        _saving ||
        _openingReports) {
      return;
    }
    final epoch = ++_previewEpoch;
    _previewCancel = Completer<void>();
    setState(() => _openingReports = true);
    try {
      final theme = Theme.of(context).brightness.name;
      final sourceUri = reportsSourcePreviewUri(
        dataset,
        language: _language,
        theme: theme,
        filters: Map.of(_filters),
      );
      if (_validatedSourceUri != sourceUri) {
        _validatedCompactUri = null;
      }
      final uri = compact
          ? _validatedCompactUri ??
                await widget.studies.publicReportEmbedPreview(
                  report: report,
                  dataset: dataset,
                  language: _language,
                  theme: theme,
                  filters: Map.of(_filters),
                  cancel: _previewCancel!.future,
                )
          : reportsSourcePreviewUri(
              dataset,
              language: _language,
              theme: theme,
              filters: Map.of(_filters),
            );
      if (!mounted ||
          epoch != _previewEpoch ||
          _dataset?.externalRef != dataset.externalRef) {
        return;
      }
      if (compact && _validatedCompactUri == null) {
        setState(() {
          _validatedCompactUri = uri;
          _validatedSourceUri = sourceUri;
        });
        return;
      }
      final opened =
          await (widget.openReports?.call(uri) ??
              launchUrl(
                uri,
                mode: LaunchMode.externalApplication,
                webOnlyWindowName: '_blank',
              ));
      if (!opened) {
        throw StateError('Reports preview did not open');
      }
    } catch (_) {
      if (mounted && epoch == _previewEpoch) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('reportsVisualOpenFailed'))),
        );
      }
    } finally {
      if (mounted && epoch == _previewEpoch) {
        setState(() => _openingReports = false);
      }
    }
  }

  Widget _officialPreviewActions() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          TextButton.icon(
            onPressed: _openingReports || _saving ? null : () => _openReports(),
            icon: const Icon(Icons.open_in_new),
            label: Text(context.tr('reportsVisualOpenSource')),
          ),
          if (_report?.isRestricted == false &&
              _dataset?.visibility == 'public')
            TextButton.icon(
              onPressed: _openingReports || _saving
                  ? null
                  : () => _openReports(compact: true),
              icon: const Icon(Icons.preview_outlined),
              label: Text(
                context.tr(
                  _validatedCompactUri == null
                      ? 'reportsVisualCheckCompact'
                      : 'reportsVisualOpenCompact',
                ),
              ),
            ),
          if (_openingReports)
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
      Text(
        context.tr('reportsVisualLivePreviewNotice'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );

  void _retry() {
    if (_pendingVisualJob != null && _pendingVisualPng != null) {
      _save();
      return;
    }
    _discardPendingVisualUpload();
    final dataset = _dataset;
    if (dataset != null) {
      _selectDataset(dataset, preservePendingUpload: true, applyFilters: true);
      return;
    }
    final report = _report;
    if (report != null) {
      _selectReport(report);
      return;
    }
    if (_project != null) {
      _searchReports();
    } else {
      _loadProjects();
    }
  }

  void _invalidateReportsPreview() {
    _previewEpoch++;
    _validatedCompactUri = null;
    if (_previewCancel?.isCompleted == false) {
      _previewCancel!.complete();
    }
    _openingReports = false;
    _validatedSourceUri = null;
  }

  void _discardPendingVisualUpload() {
    _invalidateReportsPreview();
    final job = _pendingVisualJob;
    if (job != null) {
      unawaited(
        widget.studies
            .discardReportVisualJob(job.jobId)
            .catchError((Object _) {}),
      );
    }
    _pendingVisualJob = null;
    _pendingVisualPng = null;
  }

  Future<void> _save() async {
    final page = _page;
    final template = _template;
    final binding = _binding;
    final dataset = _dataset;
    if (!_canRender ||
        page == null ||
        template == null ||
        binding == null ||
        dataset == null) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    ui.Image? image;
    try {
      var job = _pendingVisualJob;
      var bytes = _pendingVisualPng;
      if (job == null || bytes == null) {
        await _ensureSource(dataset);
        job ??= await widget.authoring.prepareVisualJob(
          studyId: widget.studyId,
          question: widget.question,
          templateId: template.templateId,
          templateVersion: template.version,
          mapping: binding.mapping,
          config: ReportVisualSelection.typedOptions(template, binding),
          source: ReportRenderSource(
            project: dataset.project,
            report: dataset.report,
            dataset: dataset.datasetId,
            language: _language,
            filters: Map.of(_filters),
          ),
        );
        if (!mounted) return;
        setState(() => _pendingVisualJob = job);
        final authoritativePage = _preparedPage(page, job);
        if (_tableTooLong ||
            !ReportVisualSelection.fitsSnapshot(
              authoritativePage,
              template,
              authoritativePage.visual!,
            ) ||
            !reports.TemplateValidator.validate(
              template,
              authoritativePage.visual!,
              authoritativePage.descriptor,
            ).isValid) {
          throw const FormatException(
            'Prepared Reports fields do not match the template',
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 1800));
        await WidgetsBinding.instance.endOfFrame;
        final renderObject = _previewKey.currentContext?.findRenderObject();
        if (renderObject is! RenderRepaintBoundary || !renderObject.hasSize) {
          throw const FormatException(
            'Reports preview is not ready to capture',
          );
        }
        final capturedImage = await renderObject.toImage(
          pixelRatio: job.scale.toDouble(),
        );
        image = capturedImage;
        if (capturedImage.width != job.width * job.scale ||
            capturedImage.height != job.height * job.scale) {
          throw const FormatException(
            'Reports preview dimensions do not match',
          );
        }
        final data = await capturedImage.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (data == null) {
          throw const FormatException('Reports PNG is unavailable');
        }
        final capturedBytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        if (capturedBytes.length > 4 * 1024 * 1024) {
          throw const FormatException('Reports PNG exceeds the upload limit');
        }
        final pngHeader = ByteData.sublistView(capturedBytes);
        if (capturedBytes.length < 24 ||
            capturedBytes[0] != 137 ||
            capturedBytes[1] != 80 ||
            capturedBytes[2] != 78 ||
            capturedBytes[3] != 71 ||
            capturedBytes[4] != 13 ||
            capturedBytes[5] != 10 ||
            capturedBytes[6] != 26 ||
            capturedBytes[7] != 10 ||
            pngHeader.getUint32(16) != capturedImage.width ||
            pngHeader.getUint32(20) != capturedImage.height) {
          throw const FormatException('Reports output is not a valid PNG');
        }
        bytes = Uint8List.fromList(capturedBytes);
        _pendingVisualJob = job;
        _pendingVisualPng = bytes;
      }
      await widget.authoring.uploadVisual(
        studyId: widget.studyId,
        question: widget.question,
        job: job,
        pngBytes: bytes,
      );
      if (mounted) {
        _discardPendingVisualUpload();
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        if (error is QuestionAuthoringException &&
            (error.statusCode == 404 || error.statusCode == 409)) {
          _discardPendingVisualUpload();
        }
        setState(() {
          if ((error is QuestionAuthoringException &&
                  error.statusCode == 401) ||
              (error is StudyApiException && error.statusCode == 401)) {
            _failure(error);
          } else {
            _error = context.tr(
              error is QuestionAuthoringException && error.statusCode == 409
                  ? 'reportsVisualSourceChanged'
                  : 'questionVisualSaveError',
            );
          }
        });
      }
    } finally {
      image?.dispose();
      if (mounted) setState(() => _saving = false);
    }
  }

  reports.DatasetPage _preparedPage(
    reports.DatasetPage loadedPage,
    PreparedQuestionVisualJob job,
  ) => reports.DatasetPage(
    descriptor: reports.DatasetDescriptor(
      datasetId: loadedPage.descriptor.datasetId,
      title: loadedPage.descriptor.title,
      description: loadedPage.descriptor.description,
      equation: loadedPage.descriptor.equation,
      fields: job.fields
          .map(reports.FieldInfo.fromJson)
          .toList(growable: false),
      filters: loadedPage.descriptor.filters,
      dataTier: loadedPage.descriptor.dataTier,
      canView: loadedPage.descriptor.canView,
      visibility: loadedPage.descriptor.visibility,
      meta: loadedPage.descriptor.meta,
    ),
    rows: job.rows,
    offset: 0,
    limit: job.rows.length,
    totalRows: job.rows.length,
    lineage: loadedPage.lineage,
    visual: reports.CardVisualBinding(
      template: job.templateId,
      version: job.templateVersion,
      mapping: job.mapping,
      options: job.config.map((key, value) => MapEntry(key, '$value')),
    ),
  );

  Widget _searchPane({bool compact = false}) {
    if (compact && _report != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _report!.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(_project?.name ?? ''),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _saving
                    ? null
                    : () {
                        _discardPendingVisualUpload();
                        setState(() {
                          _report = null;
                          _dataset = null;
                          _page = null;
                          _template = null;
                          _binding = null;
                        });
                      },
                child: Text(context.tr('reportsVisualChangeReport')),
              ),
            ],
          ),
        ),
      );
    }
    final query = _search.text.trim().toLowerCase();
    final projects = _projects.where(
      (item) =>
          query.isEmpty ||
          '${item.name} ${item.slug}'.toLowerCase().contains(query),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_project != null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _saving
                  ? null
                  : () {
                      _epoch++;
                      _debounce?.cancel();
                      _discardPendingVisualUpload();
                      setState(() {
                        _project = null;
                        _report = null;
                        _dataset = null;
                        _page = null;
                        _template = null;
                        _binding = null;
                        _results = null;
                        _loading = false;
                        _error = null;
                        _search.clear();
                      });
                    },
              icon: const Icon(Icons.arrow_back),
              label: Text(_project!.name),
            ),
          ),
          const SizedBox(height: 8),
        ],
        TextField(
          key: const ValueKey('reports-visual-search'),
          controller: _search,
          enabled: !_saving,
          onChanged: _queryChanged,
          onSubmitted: (_) => _searchReports(),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: context.tr(
              _project == null
                  ? 'reportsVisualSearchProjects'
                  : 'reportsVisualSearchReports',
            ),
            suffixIcon: IconButton(
              tooltip: context.tr('reportsVisualClear'),
              onPressed: _saving
                  ? null
                  : () {
                      _search.clear();
                      _queryChanged('');
                      if (_project != null) _searchReports();
                    },
              icon: const Icon(Icons.clear),
            ),
          ),
        ),
        if (_project != null) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _tier,
            decoration: InputDecoration(
              labelText: context.tr('reportsVisualTier'),
            ),
            items: [
              DropdownMenuItem(
                value: null,
                child: Text(
                  context.tr('reportsVisualAllTiers'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              for (final tier in ['sample', 'hybrid', 'real'])
                DropdownMenuItem(
                  value: tier,
                  child: Text(
                    context.tr('reportsVisualTier_$tier'),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _saving
                ? null
                : (value) {
                    setState(() => _tier = value);
                    _queryChanged(_search.text);
                    _searchReports();
                  },
          ),
        ],
        const SizedBox(height: 16),
        if (_loading) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Semantics(liveRegion: true, child: Text(context.tr('loading'))),
        ],
        if (_project == null)
          for (final project in projects)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  title: Text(project.name),
                  subtitle: Text(
                    context.trParams('reportsVisualReportCount', {
                      'count': '${project.reportCount}',
                    }),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _saving ? null : () => _selectProject(project),
                ),
              ),
            ),
        if (_project == null && !_loading && projects.isEmpty)
          Text(context.tr('reportsVisualNoProjects')),
        if (_project == null && _moreProjects)
          TextButton(
            onPressed: _loading || _saving
                ? null
                : () => _loadProjects(more: true),
            child: Text(context.tr('reportsVisualMoreProjects')),
          ),
        if (_project != null && _results != null) ...[
          for (final report in _results!.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                margin: EdgeInsets.zero,
                color: identical(report, _report)
                    ? Theme.of(context).colorScheme.secondaryContainer
                    : null,
                child: ListTile(
                  title: Text(report.title),
                  subtitle: Text(
                    context.tr(
                      report.canView
                          ? (report.isRestricted
                                ? 'reportsVisualRestricted'
                                : 'reportsVisualReadable')
                          : 'reportsVisualDenied',
                    ),
                  ),
                  trailing: Icon(
                    report.canView ? Icons.chevron_right : Icons.lock_outline,
                  ),
                  onTap: _saving || !report.canView
                      ? null
                      : () => _selectReport(report),
                ),
              ),
            ),
          if (!_loading && _results!.items.isEmpty)
            Text(context.tr('reportsVisualNoMatches')),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: context.tr('reportsVisualPrevious'),
                icon: const Icon(Icons.chevron_left),
                onPressed: _loading || _saving || _results!.page <= 1
                    ? null
                    : () => _searchReports(page: _results!.page - 1),
              ),
              Flexible(
                child: Text(
                  context.trParams('reportsVisualPage', {
                    'page': '${_results!.page}',
                    'total': '${_results!.total}',
                  }),
                ),
              ),
              IconButton(
                tooltip: context.tr('reportsVisualNext'),
                icon: const Icon(Icons.chevron_right),
                onPressed: _loading || _saving || !_results!.hasNext
                    ? null
                    : () => _searchReports(page: _results!.page + 1),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _filterControls(reports.DatasetPage page) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.tr('reportsVisualFilters'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      for (final filter in page.descriptor.filters)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: filter.type == 'category'
              ? DropdownButtonFormField<String>(
                  key: ValueKey('${_dataset?.externalRef}:${filter.field}'),
                  initialValue: _filters['f.${filter.field}'],
                  isExpanded: true,
                  decoration: InputDecoration(labelText: filter.label),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(context.tr('reportsVisualAllValues')),
                    ),
                    for (final option in filter.options)
                      DropdownMenuItem(
                        value: '${option.value}',
                        child: Text(
                          option.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          setState(() {
                            if (value == null) {
                              _filters.remove('f.${filter.field}');
                            } else {
                              _filters['f.${filter.field}'] = value;
                            }
                            _invalidateReportsPreview();
                            _filtersDirty = true;
                          });
                        },
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(filter.label),
                    const SizedBox(height: 6),
                    for (final bound in ['from', 'to'])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TextFormField(
                          key: ValueKey(
                            '${_dataset?.externalRef}:${filter.field}:$bound',
                          ),
                          initialValue: _filters['f.${filter.field}.$bound'],
                          enabled: !_saving,
                          decoration: InputDecoration(
                            labelText: context.tr('reportsVisual_$bound'),
                            hintText: filter.type == 'date'
                                ? 'YYYY-MM-DD'
                                : '${bound == 'from' ? filter.min ?? '' : filter.max ?? ''}',
                          ),
                          onChanged: (value) {
                            setState(() {
                              if (value.trim().isEmpty) {
                                _filters.remove('f.${filter.field}.$bound');
                              } else {
                                _filters['f.${filter.field}.$bound'] = value
                                    .trim();
                              }
                              _invalidateReportsPreview();
                              _filtersDirty = true;
                            });
                          },
                        ),
                      ),
                  ],
                ),
        ),
      if (page.descriptor.filters.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: _saving || _loading || !_filtersDirty
                ? null
                : () => _selectDataset(_dataset!, applyFilters: true),
            child: Text(context.tr('reportsVisualApplyFilters')),
          ),
        ),
    ],
  );

  Widget _visualPane() {
    final loaded = _page, template = _template, job = _pendingVisualJob;
    final page = loaded == null || job == null
        ? loaded
        : _preparedPage(loaded, job);
    final binding = job == null ? _binding : page?.visual;
    final renderPage = page == null || template == null || binding == null
        ? page
        : ReportVisualSelection.project(page, template, binding);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_report == null) Text(context.tr('reportsVisualChooseReport')),
        if (_report != null) ...[
          Text(_report!.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          DropdownButtonFormField<ReportDatasetPickerItem>(
            key: ValueKey(_report!.report),
            initialValue: _dataset,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: context.tr('questionVisualSelectDataset'),
            ),
            items: [
              for (final dataset in _datasets)
                DropdownMenuItem(
                  value: dataset,
                  child: Text(dataset.title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _loading || _saving
                ? null
                : (value) {
                    if (value != null) _selectDataset(value);
                  },
          ),
          if (!_loading &&
              !_filtersDirty &&
              _dataset != null &&
              _page != null &&
              _dataset!.canView)
            _officialPreviewActions(),
          if (!_loading && _datasets.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(context.tr('questionVisualNoDatasets')),
            ),
        ],
        if (page != null) ...[
          const SizedBox(height: 20),
          Text(
            context.trParams('reportsVisualRows', {
              'shown': '${page.rows.length}',
              'total': '${page.totalRows}',
            }),
          ),
          const SizedBox(height: 12),
          _filterControls(page),
          const SizedBox(height: 20),
          DropdownButtonFormField<reports.VisualTemplate>(
            key: ValueKey(
              '${_dataset?.externalRef}:${template?.templateId}:${template?.version}',
            ),
            initialValue: template,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: context.tr('reportsVisualTemplate'),
            ),
            items: [
              for (final candidate in _templates)
                DropdownMenuItem(
                  value: candidate,
                  enabled: ReportVisualSelection.supported(candidate),
                  child: Text(
                    '${candidate.title} · v${candidate.version}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _saving || _loading ? null : _selectTemplate,
          ),
          if (_templates.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(context.tr('reportsVisualNoTemplates')),
            ),
          if (template != null && binding != null) ...[
            const SizedBox(height: 16),
            Text(
              context.tr('reportsVisualMapping'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final slot in template.slots)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: slot.slotName,
                    helperText: context.trParams('reportsVisualSlotCount', {
                      'min': '${slot.isRequired ? slot.minCount : 0}',
                      'max': '${slot.maxCount}',
                    }),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final field in ReportVisualSelection.fieldsFor(
                        slot,
                        page.descriptor,
                      ))
                        FilterChip(
                          label: Text(
                            '${field.label}${(field.unit?.isEmpty ?? true) ? '' : ' (${field.unit})'}',
                          ),
                          selected:
                              binding.mapping[slot.slotName]?.contains(
                                field.name,
                              ) ==
                              true,
                          onSelected: _saving || _loading
                              ? null
                              : (selected) {
                                  final fields = List<String>.of(
                                    binding.mapping[slot.slotName] ?? [],
                                  );
                                  if (selected &&
                                      fields.length >= slot.maxCount) {
                                    return;
                                  }
                                  if (selected) {
                                    fields.add(field.name);
                                  } else {
                                    fields.remove(field.name);
                                  }
                                  _discardPendingVisualUpload();
                                  setState(
                                    () => _binding = reports.CardVisualBinding(
                                      template: binding.template,
                                      version: binding.version,
                                      mapping: {
                                        ...binding.mapping,
                                        slot.slotName: fields,
                                      },
                                      options: binding.options,
                                    ),
                                  );
                                },
                        ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 20),
          if (_filtersDirty)
            Text(context.tr('reportsVisualApplyFirst'))
          else if (page.totalRows > page.rows.length)
            Text(context.tr('questionVisualDatasetTooLarge'))
          else if (page.rows.isEmpty)
            Text(context.tr('reportsVisualNoRows'))
          else if (_tableTooLong)
            Text(context.tr('reportsVisualTableLimit'))
          else if (template != null &&
              binding != null &&
              reports.TemplateValidator.validate(
                template,
                binding,
                page.descriptor,
              ).isValid &&
              !ReportVisualSelection.fitsSnapshot(page, template, binding))
            Text(context.tr('reportsVisualImageLimit'))
          else if (!_canRender)
            Text(context.tr('reportsVisualCompleteMapping')),
          if (_canRender && template != null && binding != null) ...[
            const SizedBox(height: 12),
            Semantics(
              label: context.tr('reportsVisualPreview'),
              child: AspectRatio(
                aspectRatio: 800 / 480,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: RepaintBoundary(
                    key: _previewKey,
                    child: SizedBox(
                      width: 800,
                      height: 480,
                      child: ColoredBox(
                        color: Theme.of(context).colorScheme.surface,
                        child:
                            (template.visual == 'table' ||
                                (template.visual == 'auto' &&
                                    reports.VisualChooser.auto(renderPage!) ==
                                        reports.Visual.table))
                            ? ReportsTableSnapshot(
                                page: renderPage!,
                                binding: binding,
                              )
                            : reports.VisualChooser.buildTemplate(
                                page: renderPage!,
                                template: template,
                                binding: binding,
                                full: true,
                                height: 480,
                                title: page.descriptor.title,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(context.tr('reportsVisualSnapshotNotice')),
          ],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(16),
    child: SizedBox(
      width: 1120,
      height: MediaQuery.sizeOf(context).height * .9,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('questionVisualTitle'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  if (box.maxWidth >= 850) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 310,
                          child: SingleChildScrollView(child: _searchPane()),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: SingleChildScrollView(child: _visualPane()),
                        ),
                      ],
                    );
                  }
                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _searchPane(compact: true),
                        const SizedBox(height: 28),
                        _visualPane(),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(child: Text(_error!)),
                    if (!_denied)
                      TextButton(
                        onPressed: _saving ? null : _retry,
                        child: Text(context.tr('retry')),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 8,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: Text(context.tr('cancel')),
                ),
                FilledButton.icon(
                  onPressed:
                      _canRender && !_loading && !_saving && _error == null
                      ? _save
                      : null,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(context.tr('questionVisualSave')),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
