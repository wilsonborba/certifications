import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/authoring.dart';
import 'package:certifications/domain/models/public_question_catalog.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/public_question_api_service.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:flutter/material.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/rendering.dart';
import 'package:reports_view/reports_view.dart' as reports;

class QuestionAuthoringScreen extends StatefulWidget {
  const QuestionAuthoringScreen({
    super.key,
    required this.studyId,
    required this.studyTitle,
    required this.onPublished,
    this.authoringService,
    this.publicQuestionService,
    this.studyApiService,
  });

  final String studyId;
  final String studyTitle;
  final VoidCallback onPublished;
  final QuestionAuthoringService? authoringService;
  final PublicQuestionApiService? publicQuestionService;
  final StudyApiService? studyApiService;

  @override
  State<QuestionAuthoringScreen> createState() =>
      _QuestionAuthoringScreenState();
}

class _QuestionAuthoringScreenState extends State<QuestionAuthoringScreen> {
  late final _authoring = widget.authoringService ?? QuestionAuthoringService();
  late final _publicQuestions =
      widget.publicQuestionService ?? PublicQuestionApiService();
  late final _studyApi = widget.studyApiService ?? StudyApiService();
  late Future<List<AuthoringQuestionPreview>> _questions = _authoring
      .listPreview(widget.studyId);
  final _searchController = TextEditingController();
  PublicQuestionCatalogPage? _catalogPage;
  final Set<String> _selectedVersionIds = {};
  bool _loadingCatalog = false;
  bool _reusing = false;
  bool _publishing = false;
  bool _editing = false;
  Timer? _catalogDebounce;
  int _catalogRevision = 0;
  bool _catalogStarted = false;
  String? _catalogError;
  final Map<String, PublicQuestionCatalogItem> _selectedPreviews = {};
  String? _selectedQuestionId;

  @override
  void dispose() {
    _catalogDebounce?.cancel();
    _catalogRevision++;
    _searchController.dispose();
    super.dispose();
  }

  void _reloadQuestions() {
    setState(() {
      _questions = _authoring.listPreview(widget.studyId);
    });
  }

  Future<void> _editQuestion([AuthoringQuestionPreview? preview]) async {
    if (_editing || ModalRoute.of(context)?.isCurrent != true) return;
    setState(() => _editing = true);
    var saving = false;
    try {
      AuthoringQuestion? question;
      if (preview != null) {
        question = await _authoring.getForEdit(widget.studyId, preview.id);
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        if (question.versionId != preview.versionId) {
          _reloadQuestions();
          _showMessage(context.tr('questionChangedSincePreview'));
          return;
        }
      }
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final draft = await showDialog<_QuestionDraft>(
        context: context,
        builder: (_) => _QuestionEditorDialog(question: question),
      );
      if (draft == null || !mounted) return;
      saving = true;
      if (question == null) {
        final saved = await _authoring.create(
          studyId: widget.studyId,
          language: draft.language,
          prompt: draft.prompt,
          alternatives: draft.alternatives,
          correctId: draft.correctId,
          explanation: draft.explanation,
          citationRef: draft.citationRef,
        );
        _selectedQuestionId = saved.id;
      } else {
        await _authoring.update(
          studyId: widget.studyId,
          question: question,
          language: draft.language,
          prompt: draft.prompt,
          alternatives: draft.alternatives,
          correctId: draft.correctId,
          explanation: draft.explanation,
          citationRef: draft.citationRef,
        );
      }
      if (mounted) _reloadQuestions();
    } on QuestionAuthoringException catch (error) {
      if (mounted) {
        if (error.statusCode == 409) {
          _reloadQuestions();
          _showMessage(context.tr('questionChangedSincePreview'));
        } else if (!saving) {
          _showMessage(context.tr('questionLoadError'));
        } else {
          _showMessage(
            context.trParams('questionSaveError', {
              'status': '${error.statusCode}',
            }),
          );
        }
      }
    } on FormatException {
      if (mounted) _showMessage(context.tr('questionResponseInvalid'));
    } catch (_) {
      if (mounted) _showMessage(context.tr('errorGeneric'));
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _addVisual(AuthoringQuestionPreview question) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _QuestionVisualDialog(
        studyId: widget.studyId,
        question: question,
        authoring: _authoring,
        studies: _studyApi,
      ),
    );
    if (saved == true && mounted) _reloadQuestions();
  }

  Future<void> _importCsv() async {
    final imported = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _CsvImportDialog(studyId: widget.studyId, service: _authoring),
    );
    if (imported == true && mounted) _reloadQuestions();
  }

  void _scheduleCatalogSearch(String value) {
    _catalogDebounce?.cancel();
    final revision = ++_catalogRevision;
    setState(() {
      _catalogStarted = true;
      _catalogPage = null;
      _catalogError = null;
      _loadingCatalog = true;
    });
    _catalogDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_loadCatalog(value.trim(), 0, revision));
    });
  }

  Future<void> _searchCatalog({int offset = 0}) {
    _catalogDebounce?.cancel();
    final revision = ++_catalogRevision;
    final query = _searchController.text.trim();
    setState(() {
      _catalogStarted = true;
      _catalogPage = null;
      _catalogError = null;
      _loadingCatalog = true;
    });
    return _loadCatalog(query, offset, revision);
  }

  Future<void> _loadCatalog(String query, int offset, int revision) async {
    try {
      final page = await _publicQuestions.search(
        query: query.isEmpty ? null : query,
        limit: 20,
        offset: offset,
      );
      if (mounted && revision == _catalogRevision) {
        setState(() => _catalogPage = page);
      }
    } on FormatException {
      if (mounted && revision == _catalogRevision) {
        setState(() => _catalogError = 'questionResponseInvalid');
      }
    } catch (_) {
      if (mounted && revision == _catalogRevision) {
        setState(() => _catalogError = 'questionLoadError');
      }
    } finally {
      if (mounted && revision == _catalogRevision) {
        setState(() => _loadingCatalog = false);
      }
    }
  }

  void _selectPublicQuestion(PublicQuestionCatalogItem item, bool selected) {
    if (_reusing) return;
    setState(() {
      if (selected && _selectedVersionIds.length < 50) {
        _selectedVersionIds.add(item.questionVersionId);
        _selectedPreviews[item.questionVersionId] = item;
      } else if (!selected) {
        _selectedVersionIds.remove(item.questionVersionId);
        _selectedPreviews.remove(item.questionVersionId);
      }
    });
  }

  Future<void> _reuseSelected() async {
    if (_selectedVersionIds.isEmpty || _selectedVersionIds.length > 50) return;
    setState(() => _reusing = true);
    try {
      final result = await _publicQuestions.reuseSelected(
        studyId: widget.studyId,
        questionVersionIds: _selectedVersionIds.toList(growable: false),
      );
      if (!mounted) return;
      _selectedVersionIds.clear();
      _selectedPreviews.clear();
      _showMessage(
        context.trParams('questionReuseResult', {
          'added': '${result.addedCount}',
          'present': '${result.alreadyPresentCount}',
        }),
      );
      _reloadQuestions();
    } on FormatException {
      if (mounted) _showMessage(context.tr('questionResponseInvalid'));
    } catch (_) {
      if (mounted) _showMessage(context.tr('errorGeneric'));
    } finally {
      if (mounted) setState(() => _reusing = false);
    }
  }

  Future<void> _publish() async {
    final draft = await showDialog<_PublishDraft>(
      context: context,
      builder: (_) => _PublishDialog(title: widget.studyTitle),
    );
    if (draft == null || !mounted) return;
    setState(() => _publishing = true);
    try {
      final published = await _authoring.publish(
        studyId: widget.studyId,
        title: draft.title,
        tags: draft.tags,
      );
      if (!mounted) return;
      widget.onPublished();
      _showMessage(context.tr('questionPublished'));
      Navigator.pushReplacementNamed(
        context,
        '/v1/quizzes/${Uri.encodeComponent(published.id)}',
      );
    } on QuestionAuthoringException catch (error) {
      if (mounted) {
        _showMessage(
          context.trParams('questionPublishError', {
            'status': '${error.statusCode}',
          }),
        );
      }
    } on FormatException {
      if (mounted) _showMessage(context.tr('questionResponseInvalid'));
    } catch (_) {
      if (mounted) _showMessage(context.tr('errorGeneric'));
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _takeOwnedQuiz() async {
    try {
      final study = await _studyApi.get(widget.studyId);
      if (!mounted) return;
      if (study.quizId.isEmpty) {
        _showMessage(context.tr('questionListEmpty'));
        return;
      }
      await Navigator.pushNamed(
        context,
        '/v1/quizzes/${Uri.encodeComponent(study.quizId)}?take=true',
      );
    } catch (_) {
      if (mounted) _showMessage(context.tr('questionLoadError'));
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: WorkspaceShellScope.contains(context)
          ? null
          : AppBar(title: Text(context.tr('questionReviewTitle'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: FutureBuilder<List<AuthoringQuestionPreview>>(
            future: _questions,
            builder: (context, snapshot) {
              final questions =
                  snapshot.data ?? const <AuthoringQuestionPreview>[];
              final selectedIndex = questions.indexWhere(
                (q) => q.id == _selectedQuestionId,
              );
              final index = selectedIndex < 0 ? 0 : selectedIndex;
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    widget.studyTitle,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(context.tr('questionReviewBody')),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _takeOwnedQuiz,
                        icon: const Icon(Icons.play_arrow),
                        label: Text(context.tr('authoringTakeQuiz')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.pushNamed(
                          context,
                          '/v1/studies/${Uri.encodeComponent(widget.studyId)}?intent=authoring',
                        ),
                        icon: const Icon(Icons.auto_awesome),
                        label: Text(context.tr('authoringGenerate')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ExpansionTile(
                    key: const Key('authoring-tools'),
                    title: Text(context.tr('authoringTools')),
                    children: [
                      _buildVisualNotice(),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () => _editQuestion(),
                            icon: const Icon(Icons.add),
                            label: Text(context.tr('addManualQuestion')),
                          ),
                          OutlinedButton.icon(
                            onPressed: _importCsv,
                            icon: const Icon(Icons.upload_file_outlined),
                            label: Text(context.tr('importCsv')),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ExpansionTile(
                    key: const Key('authoring-discovery'),
                    title: Text(context.tr('reusePublicQuestions')),
                    onExpansionChanged: (open) {
                      if (open && !_catalogStarted) _searchCatalog();
                    },
                    children: [_buildPublicCatalog(colors)],
                  ),
                  const SizedBox(height: 24),
                  if (questions.isEmpty)
                    Text(
                      context.tr('questionListTitle'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (snapshot.hasError)
                    _StatusCard(
                      message: context.tr('questionLoadError'),
                      action: TextButton(
                        onPressed: _reloadQuestions,
                        child: Text(context.tr('retry')),
                      ),
                    )
                  else if ((snapshot.data ?? const []).isEmpty)
                    _StatusCard(message: context.tr('questionListEmpty'))
                  else ...[
                    DropdownButtonFormField<String>(
                      key: ValueKey('authoring-question-$index'),
                      initialValue: questions[index].id,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('questionListTitle'),
                      ),
                      items: [
                        for (var i = 0; i < questions.length; i++)
                          DropdownMenuItem(
                            value: questions[i].id,
                            child: Text(
                              '${i + 1}. ${questions[i].prompt}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (id) =>
                          setState(() => _selectedQuestionId = id),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          key: const Key('authoring-previous-question'),
                          tooltip: context.tr('previous'),
                          onPressed: index > 0
                              ? () => setState(
                                  () => _selectedQuestionId =
                                      questions[index - 1].id,
                                )
                              : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text('${index + 1} / ${questions.length}'),
                        IconButton(
                          key: const Key('authoring-next-question'),
                          tooltip: context.tr('next'),
                          onPressed: index + 1 < questions.length
                              ? () => setState(
                                  () => _selectedQuestionId =
                                      questions[index + 1].id,
                                )
                              : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    _QuestionCard(
                      question: questions[index],
                      onEdit: _editing
                          ? null
                          : () => _editQuestion(questions[index]),
                      onAddVisual: () => _addVisual(questions[index]),
                    ),
                  ],
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed:
                        _publishing ||
                            snapshot.connectionState ==
                                ConnectionState.waiting ||
                            (snapshot.data ?? const []).isEmpty
                        ? null
                        : _publish,
                    icon: _publishing
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.public),
                    label: Text(context.tr('publishQuestionSet')),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPublicCatalog(ColorScheme colors) {
    final page = _catalogPage;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr('reusePublicQuestionsBody')),
          const SizedBox(height: 12),
          TextField(
            key: const Key('public-question-search'),
            controller: _searchController,
            onChanged: _scheduleCatalogSearch,
            onSubmitted: (_) => _searchCatalog(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: context.tr('searchPublicQuestions'),
              border: const OutlineInputBorder(),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      key: const Key('clear-public-question-search'),
                      tooltip: context.tr('clearFilters'),
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _searchCatalog();
                      },
                    ),
                  IconButton(
                    tooltip: context.tr('search'),
                    onPressed: () => _searchCatalog(),
                    icon: const Icon(Icons.search),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(),
          if (_loadingCatalog)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(),
            ),
          if (_catalogError != null)
            _StatusCard(
              message: context.tr(_catalogError!),
              action: TextButton(
                onPressed: () => _searchCatalog(),
                child: Text(context.tr('retry')),
              ),
            ),
          if (page != null && !_loadingCatalog) ...[
            if (page.items.isEmpty)
              _StatusCard(message: context.tr('publicQuestionNoResults')),
            ...page.items.map(_buildCatalogItem),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: page.offset == 0
                      ? null
                      : () => _searchCatalog(
                          offset: (page.offset - page.limit).clamp(0, 1 << 30),
                        ),
                  child: Text(context.tr('previousPage')),
                ),
                if (page.items.isNotEmpty)
                  Text('${page.offset + 1}–${page.offset + page.items.length}'),
                TextButton(
                  onPressed: !page.hasMore
                      ? null
                      : () => _searchCatalog(offset: page.offset + page.limit),
                  child: Text(context.tr('nextPage')),
                ),
              ],
            ),
          ],
          if (_selectedPreviews.isNotEmpty) ...[
            const Divider(),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in _selectedPreviews.values)
                  InputChip(
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 240),
                      child: Text(
                        item.prompt,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    onDeleted: _reusing
                        ? null
                        : () => _selectPublicQuestion(item, false),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              key: const Key('reuse-selected-questions'),
              onPressed: _selectedVersionIds.isEmpty || _reusing
                  ? null
                  : _reuseSelected,
              icon: _reusing
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.playlist_add),
              label: Text(
                context.trParams('reuseSelectedCount', {
                  'count': '${_selectedVersionIds.length}',
                }),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr('publicQuestionPrivacyNotice'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogItem(PublicQuestionCatalogItem item) => Card(
    margin: const EdgeInsets.symmetric(vertical: 6),
    child: CheckboxListTile(
      key: ValueKey('public-question-${item.questionVersionId}'),
      value: _selectedVersionIds.contains(item.questionVersionId),
      onChanged:
          _reusing ||
              (!_selectedVersionIds.contains(item.questionVersionId) &&
                  _selectedVersionIds.length >= 50)
          ? null
          : (value) => _selectPublicQuestion(item, value == true),
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(item.prompt),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${item.quizTitle} · ${item.language}'),
          const SizedBox(height: 6),
          for (final text in item.alternatives)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('• $text'),
            ),
        ],
      ),
    ),
  );

  Widget _buildVisualNotice() => Card(
    child: ListTile(
      leading: const Icon(Icons.insert_chart_outlined),
      title: Text(context.tr('questionVisualTitle')),
      subtitle: Text(context.tr('questionVisualBody')),
    ),
  );
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.onEdit,
    required this.onAddVisual,
  });

  final AuthoringQuestionPreview question;
  final VoidCallback? onEdit;
  final VoidCallback onAddVisual;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 10),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  question.prompt,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: context.tr('editQuestion'),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final option in question.alternatives)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  const Icon(Icons.radio_button_unchecked, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      option.id == null
                          ? '• ${option.text}'
                          : '${option.id!.toUpperCase()}. ${option.text}',
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          const SizedBox(height: 8),
          Text(
            context.trParams('questionOriginLabel', {
              'origin': _originLabel(context, question.origin),
            }),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed:
                    question.sourceScope == 'reused_public_question_version'
                    ? null
                    : onAddVisual,
                icon: const Icon(Icons.insert_chart_outlined),
                label: Text(context.tr('questionVisualAdd')),
              ),
              if (question.visuals.isNotEmpty)
                Text(
                  context.trParams('questionVisualSavedCount', {
                    'count': '${question.visuals.length}',
                  }),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _QuestionVisualDialog extends StatefulWidget {
  const _QuestionVisualDialog({
    required this.studyId,
    required this.question,
    required this.authoring,
    required this.studies,
  });

  final String studyId;
  final QuestionRevision question;
  final QuestionAuthoringService authoring;
  final StudyApiService studies;

  @override
  State<_QuestionVisualDialog> createState() => _QuestionVisualDialogState();
}

class _QuestionVisualDialogState extends State<_QuestionVisualDialog> {
  final _previewKey = GlobalKey();
  List<ReportPickerItem> _reports = const [];
  List<ReportDatasetPickerItem> _datasets = const [];
  ReportPickerItem? _report;
  ReportDatasetPickerItem? _dataset;
  reports.DatasetPage? _page;
  reports.VisualTemplate? _template;
  PreparedQuestionVisualJob? _pendingVisualJob;
  Uint8List? _pendingVisualPng;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  String get _language {
    final language = Localizations.localeOf(context).languageCode;
    return language == 'pt' ? 'pt-BR' : language;
  }

  Future<void> _loadReports() async {
    setState(() {
      _loading = true;
      _error = null;
      _reports = const [];
      _datasets = const [];
      _report = null;
      _dataset = null;
      _page = null;
      _template = null;
    });
    try {
      final reports = await widget.studies.listReports();
      if (mounted) setState(() => _reports = reports);
    } catch (_) {
      if (mounted) {
        setState(() => _error = context.tr('questionVisualLoadError'));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectReport(ReportPickerItem? report) async {
    if (report == null) return;
    _discardPendingVisualUpload();
    setState(() {
      _report = report;
      _datasets = const [];
      _dataset = null;
      _page = null;
      _template = null;
      _loading = true;
      _error = null;
    });
    try {
      final datasets = await widget.studies.listReportDatasets(report);
      if (mounted && _report == report) setState(() => _datasets = datasets);
    } catch (_) {
      if (mounted && _report == report) {
        setState(() => _error = context.tr('questionVisualLoadError'));
      }
    } finally {
      if (mounted && _report == report) setState(() => _loading = false);
    }
  }

  Future<void> _selectDataset(
    ReportDatasetPickerItem? dataset, {
    bool preservePendingUpload = false,
  }) async {
    final report = _report;
    if (dataset == null || report == null) return;
    if (!preservePendingUpload) _discardPendingVisualUpload();
    setState(() {
      _dataset = dataset;
      _page = null;
      _template = null;
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        widget.studies.getReportDatasetPage(dataset, language: _language),
        widget.studies.listReportVisualTemplates(language: _language),
      ]);
      if (!mounted || _dataset != dataset) return;
      final page = results[0] as reports.DatasetPage;
      final templates = results[1] as List<reports.VisualTemplate>;
      final binding = page.visual;
      reports.VisualTemplate? template;
      if (binding != null) {
        for (final candidate in templates) {
          if (candidate.templateId == binding.template &&
              candidate.version == binding.version) {
            template = candidate;
            break;
          }
        }
      }
      setState(() {
        _page = page;
        _template = template;
      });
    } catch (_) {
      if (mounted && _dataset == dataset) {
        setState(() => _error = context.tr('questionVisualLoadError'));
      }
    } finally {
      if (mounted && _dataset == dataset) setState(() => _loading = false);
    }
  }

  bool get _canRender {
    final page = _page;
    final template = _template;
    final binding = page?.visual;
    return page != null &&
        page.rows.isNotEmpty &&
        page.rows.length == page.totalRows &&
        template != null &&
        (template.visual == 'auto' ||
            reports.VisualChooser.visualFromName(template.visual) !=
                reports.Visual.auto) &&
        binding != null &&
        reports.TemplateValidator.validate(
          template,
          binding,
          page.descriptor,
        ).isValid;
  }

  void _retry() {
    if (_pendingVisualJob != null && _pendingVisualPng != null) {
      _save();
      return;
    }
    final dataset = _dataset;
    if (dataset != null) {
      _selectDataset(dataset, preservePendingUpload: true);
      return;
    }
    final report = _report;
    if (report != null) {
      _selectReport(report);
      return;
    }
    _loadReports();
  }

  void _discardPendingVisualUpload() {
    _pendingVisualJob = null;
    _pendingVisualPng = null;
  }

  Future<void> _save() async {
    final page = _page;
    final template = _template;
    final binding = page?.visual;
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
        job ??= await widget.authoring.prepareVisualJob(
          studyId: widget.studyId,
          question: widget.question,
          templateId: template.templateId,
          templateVersion: template.version,
          mapping: binding.mapping,
          config: binding.options,
          source: ReportRenderSource(
            project: dataset.project,
            report: dataset.report,
            dataset: dataset.datasetId,
            language: _language,
          ),
        );
        if (!mounted) return;
        setState(() => _pendingVisualJob = job);
        final authoritativePage = _preparedPage(page, job);
        if (!reports.TemplateValidator.validate(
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
    } catch (_) {
      if (mounted) {
        setState(() => _error = context.tr('questionVisualSaveError'));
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

  @override
  Widget build(BuildContext context) {
    final loadedPage = _page;
    final job = _pendingVisualJob;
    final template = _template;
    final page = loadedPage == null || job == null
        ? loadedPage
        : _preparedPage(loadedPage, job);
    final binding = page?.visual;
    final height = MediaQuery.sizeOf(context).height;
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 920, maxHeight: height * 0.9),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('questionVisualTitle'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (_reports.isNotEmpty)
                DropdownButtonFormField<ReportPickerItem>(
                  initialValue: _report,
                  decoration: InputDecoration(
                    labelText: context.tr('questionVisualSelectReport'),
                  ),
                  items: [
                    for (final report in _reports)
                      DropdownMenuItem(
                        value: report,
                        child: Text(
                          '${report.title} · ${report.project}/${report.report}',
                        ),
                      ),
                  ],
                  onChanged: _loading || _saving ? null : _selectReport,
                ),
              if (_datasets.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<ReportDatasetPickerItem>(
                  initialValue: _dataset,
                  decoration: InputDecoration(
                    labelText: context.tr('questionVisualSelectDataset'),
                  ),
                  items: [
                    for (final dataset in _datasets)
                      DropdownMenuItem(
                        value: dataset,
                        child: Text('${dataset.title} · ${dataset.datasetId}'),
                      ),
                  ],
                  onChanged: _loading || _saving ? null : _selectDataset,
                ),
              ],
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_error!),
                      TextButton(
                        onPressed: _saving ? null : _retry,
                        child: Text(context.tr('retry')),
                      ),
                    ],
                  ),
                )
              else if (_reports.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(context.tr('questionVisualNoReports')),
                )
              else if (_report != null && !_loading && _datasets.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(context.tr('questionVisualNoDatasets')),
                )
              else if (_dataset != null && !_canRender)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    page != null && page.totalRows > page.rows.length
                        ? context.tr('questionVisualDatasetTooLarge')
                        : context.tr('questionVisualUnavailable'),
                  ),
                )
              else if (_canRender &&
                  page != null &&
                  template != null &&
                  binding != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${_dataset!.title} · ${template.title} v${template.version}',
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SingleChildScrollView(
                      child: RepaintBoundary(
                        key: _previewKey,
                        child: SizedBox(
                          width: 800,
                          height: 480,
                          child: reports.VisualChooser.buildTemplate(
                            page: page,
                            template: template,
                            binding: binding,
                            full: true,
                            height: 480,
                            title: template.title,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(context.tr('cancel')),
                  ),
                  FilledButton.icon(
                    onPressed: _canRender && !_loading && !_saving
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
}

String _originLabel(BuildContext context, String origin) => switch (origin) {
  'generated_with_cortex' => context.tr('originAppGeneration'),
  'supplied_by_creator' => context.tr('originCreatorSupplied'),
  _ => context.tr('originUnknown'),
};

class _QuestionDraft {
  const _QuestionDraft({
    required this.language,
    required this.prompt,
    required this.alternatives,
    required this.correctId,
    required this.explanation,
    required this.citationRef,
  });

  final String language;
  final String prompt;
  final List<AuthoringAlternative> alternatives;
  final String correctId;
  final String explanation;
  final String citationRef;
}

class _QuestionEditorDialog extends StatefulWidget {
  const _QuestionEditorDialog({this.question});
  final AuthoringQuestion? question;

  @override
  State<_QuestionEditorDialog> createState() => _QuestionEditorDialogState();
}

class _QuestionEditorDialogState extends State<_QuestionEditorDialog> {
  late final _prompt = TextEditingController(text: widget.question?.prompt);
  late final _explanation = TextEditingController(
    text: widget.question?.explanation,
  );
  late final _citation = TextEditingController(
    text: widget.question?.citationRef,
  );
  late final List<String> _optionIds = widget.question == null
      ? List.generate(4, (index) => String.fromCharCode(97 + index))
      : widget.question!.alternatives.map((item) => item.id).toList();
  late final List<TextEditingController> _options = widget.question == null
      ? List.generate(_optionIds.length, (_) => TextEditingController())
      : widget.question!.alternatives
            .map((item) => TextEditingController(text: item.text))
            .toList();
  late String _language = widget.question?.language ?? 'en';
  late String _correctId = widget.question?.correctId ?? 'a';
  String? _validation;

  @override
  void dispose() {
    _prompt.dispose();
    _explanation.dispose();
    _citation.dispose();
    for (final option in _options) {
      option.dispose();
    }
    super.dispose();
  }

  void _save() {
    final alternatives = <AuthoringAlternative>[];
    for (var index = 0; index < _options.length; index++) {
      final text = _options[index].text.trim();
      if (text.isNotEmpty) {
        alternatives.add(
          AuthoringAlternative(id: _optionIds[index], text: text),
        );
      }
    }
    if (_prompt.text.trim().isEmpty || _explanation.text.trim().isEmpty) {
      setState(() => _validation = context.tr('questionRequiredFields'));
      return;
    }
    if (alternatives.length < 2 ||
        !alternatives.any((item) => item.id == _correctId)) {
      setState(() => _validation = context.tr('questionChoicesValidation'));
      return;
    }
    Navigator.of(context).pop(
      _QuestionDraft(
        language: _language,
        prompt: _prompt.text.trim(),
        alternatives: alternatives,
        correctId: _correctId,
        explanation: _explanation.text.trim(),
        citationRef: _citation.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeIds = _options
        .asMap()
        .entries
        .where((entry) => entry.value.text.trim().isNotEmpty)
        .map((entry) => _optionIds[entry.key])
        .toList();
    return AlertDialog(
      title: Text(
        context.tr(
          widget.question == null ? 'addManualQuestion' : 'editQuestion',
        ),
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _language,
                decoration: InputDecoration(labelText: context.tr('language')),
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'pt-BR', child: Text('Português')),
                  DropdownMenuItem(value: 'th', child: Text('ไทย')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _language = value);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _prompt,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: context.tr('questionPrompt'),
                ),
              ),
              const SizedBox(height: 10),
              for (var index = 0; index < _options.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _options[index],
                    decoration: InputDecoration(
                      labelText: context.trParams('optionNumber', {
                        'letter': String.fromCharCode(65 + index),
                      }),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              DropdownButtonFormField<String>(
                initialValue: activeIds.contains(_correctId)
                    ? _correctId
                    : activeIds.firstOrNull,
                decoration: InputDecoration(
                  labelText: context.tr('correctChoice'),
                ),
                items: [
                  for (final id in activeIds)
                    DropdownMenuItem(value: id, child: Text(id.toUpperCase())),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _correctId = value);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _explanation,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: context.tr('explanation'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _citation,
                decoration: InputDecoration(
                  labelText: context.tr('supportingSource'),
                ),
              ),
              if (_validation != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _validation!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(context.tr('saveQuestion'))),
      ],
    );
  }
}

class _CsvImportDialog extends StatefulWidget {
  const _CsvImportDialog({required this.studyId, required this.service});
  final String studyId;
  final QuestionAuthoringService service;

  @override
  State<_CsvImportDialog> createState() => _CsvImportDialogState();
}

class _CsvImportDialogState extends State<_CsvImportDialog> {
  static const _sample =
      'language,prompt,option_a,option_b,option_c,option_d,correct_option,explanation,citation_ref\n'
      'en,Capital of France?,Paris,Lyon,Nice,Marseille,a,Paris is the capital,p.1';
  late final _csv = TextEditingController(text: _sample);
  CsvImportResult? _preview;
  String? _previewCsvText;
  bool _busy = false;
  bool _confirming = false;

  @override
  void dispose() {
    _csv.dispose();
    super.dispose();
  }

  Future<void> _previewCsv() async {
    final csvText = _csv.text;
    setState(() {
      _busy = true;
      _preview = null;
      _previewCsvText = null;
    });
    try {
      final result = await widget.service.previewCsv(
        studyId: widget.studyId,
        csvText: csvText,
      );
      if (mounted && _csv.text == csvText) {
        setState(() {
          _preview = result;
          _previewCsvText = csvText;
        });
      }
    } on QuestionAuthoringException catch (error) {
      if (mounted && _csv.text == csvText) {
        _message(
          context.trParams('csvRequestError', {
            'status': '${error.statusCode}',
          }),
        );
      }
    } catch (_) {
      if (mounted && _csv.text == csvText) {
        _message(context.tr('errorGeneric'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmImport() async {
    final current = _preview;
    final csvText = _previewCsvText;
    if (current == null ||
        csvText == null ||
        csvText != _csv.text ||
        current.invalidRows.isNotEmpty) {
      return;
    }
    setState(() {
      _busy = true;
      _confirming = true;
    });
    try {
      final result = await widget.service.confirmCsv(
        studyId: widget.studyId,
        csvText: csvText,
      );
      if (!mounted) return;
      if (result.previewOnly || result.invalidRows.isNotEmpty) {
        _message(context.tr('csvConfirmRejected'));
        return;
      }
      Navigator.of(context).pop(true);
    } on QuestionAuthoringException catch (error) {
      if (mounted) {
        _message(
          context.trParams('csvRequestError', {
            'status': '${error.statusCode}',
          }),
        );
      }
    } catch (_) {
      if (mounted) _message(context.tr('errorGeneric'));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _confirming = false;
        });
      }
    }
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('importCsv')),
    content: SizedBox(
      width: 640,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('csvColumnContract')),
            const SizedBox(height: 10),
            TextField(
              controller: _csv,
              enabled: !_confirming,
              minLines: 7,
              maxLines: 12,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(border: OutlineInputBorder()),
              onChanged: (_) => setState(() {
                _preview = null;
                _previewCsvText = null;
              }),
            ),
            if (_preview != null) ...[
              const SizedBox(height: 16),
              Text(
                context.trParams('csvValidRows', {
                  'count': '${_preview!.validRows.length}',
                }),
              ),
              for (final row in _preview!.validRows)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text('${row.rowNumber}. ${row.prompt}'),
                  subtitle: Text(
                    '${row.language} · ${row.correctId.toUpperCase()}',
                  ),
                ),
              Text(
                context.trParams('csvInvalidRows', {
                  'count': '${_preview!.invalidRows.length}',
                }),
              ),
              for (final row in _preview!.invalidRows)
                ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.error_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    context.trParams('csvRowError', {
                      'row': '${row.rowNumber}',
                    }),
                  ),
                  subtitle: Text(row.error),
                ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        child: Text(context.tr('cancel')),
      ),
      OutlinedButton(
        onPressed: _busy ? null : _previewCsv,
        child: Text(context.tr('previewCsv')),
      ),
      FilledButton(
        onPressed:
            _busy ||
                _preview == null ||
                _previewCsvText != _csv.text ||
                _preview!.validRows.isEmpty ||
                _preview!.invalidRows.isNotEmpty
            ? null
            : _confirmImport,
        child: Text(context.tr('confirmImport')),
      ),
    ],
  );
}

class _PublishDraft {
  const _PublishDraft({required this.title, required this.tags});
  final String title;
  final List<String> tags;
}

class _PublishDialog extends StatefulWidget {
  const _PublishDialog({required this.title});
  final String title;

  @override
  State<_PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends State<_PublishDialog> {
  late final _title = TextEditingController(text: widget.title);
  final _tags = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _tags.dispose();
    super.dispose();
  }

  void _confirm() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final tags = _tags.text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    Navigator.of(context).pop(_PublishDraft(title: title, tags: tags));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('publishQuestionSet')),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('publishFinalWarning')),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            decoration: InputDecoration(labelText: context.tr('quizTitle')),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _tags,
            decoration: InputDecoration(
              labelText: context.tr('quizTags'),
              helperText: context.tr('quizTagsLimit'),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.tr('cancel')),
      ),
      FilledButton(
        onPressed: _title.text.trim().isEmpty ? null : _confirm,
        child: Text(context.tr('publishFinal')),
      ),
    ],
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.message, this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(child: Text(message)),
          if (action != null) action!,
        ],
      ),
    ),
  );
}
