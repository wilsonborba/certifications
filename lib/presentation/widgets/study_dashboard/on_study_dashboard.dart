import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/models/attempt_review.dart';
import 'package:certifications/domain/models/study_history.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/domain/services/study_history_api_service.dart';
import 'package:certifications/domain/services/quiz_api_service.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/presentation/components/workspace/workspace_content.dart';

/// Owner study management. Performance and certificate collections have their
/// own destinations and never block this paginated list.
class OnStudyDashboardScreen extends StatefulWidget {
  const OnStudyDashboardScreen({
    this.studyApi,
    this.historyApi,
    this.quizApi,
    this.attemptApi,
    super.key,
  });
  final StudyApiService? studyApi;
  final StudyHistoryApiService? historyApi;
  // Legacy quiz injection stays compatible; this workspace never requests
  // completed quizzes or performance metrics.
  final QuizApiService? quizApi;
  final AttemptReviewApiService? attemptApi;
  @override
  State<OnStudyDashboardScreen> createState() => _OnStudyDashboardScreenState();
}

class _OnStudyDashboardScreenState extends State<OnStudyDashboardScreen> {
  late final _api = widget.studyApi ?? StudyApiService();
  late final _attempts = widget.attemptApi ?? AttemptReviewApiService();
  final _pendingByQuiz = <String, AttemptHistoryItem>{};
  late Future<AttemptHistoryPage> _pending = _loadPending();
  Future<AttemptHistoryPage> _loadPending() async {
    final page = await _attempts.listAttempts(
      const AttemptHistoryQuery(
        status: AttemptHistoryStatus.inProgress,
        limit: 5,
      ),
    );
    if (mounted) {
      setState(() {
        _pendingByQuiz.clear();
        for (final item in page.items) {
          _pendingByQuiz.putIfAbsent(item.quizId, () => item);
        }
      });
    }
    return page;
  }

  void _navigate(String path) {
    NavigationService.go(path)?.whenComplete(() {
      if (mounted) {
        setState(() {
          _future = _load();
          _pending = _loadPending();
        });
      }
    });
  }

  late final _history = widget.historyApi ?? StudyHistoryApiService();
  final _search = TextEditingController();
  final _quiz = TextEditingController();
  DateTime? _from, _through;
  String? _tag;
  List<AvailableStudyTag> _tags = const [];
  bool _advanced = false, _invalidDates = false;
  int _loadRevision = 0;
  static const _limit = 20;
  int _offset = 0;
  String? _status;
  bool _selecting = false, _busy = false;
  final _selected = <String>{};
  final _expandedIds = <String>{};
  late Future<StudyHistoryPage> _future = _load();
  Future<StudyHistoryPage> _load() async {
    final revision = ++_loadRevision;
    final page = await _history.list(
      StudyHistoryQuery(
        q: _search.text.trim().isEmpty ? null : _search.text.trim(),
        status: _status,
        quizId: _quiz.text.trim().isEmpty ? null : _quiz.text.trim(),
        tag: _tag,
        createdFrom: StudyHistoryQuery.startOfLocalDateSeconds(_from),
        createdTo: StudyHistoryQuery.endOfLocalDateSeconds(_through),
        limit: _limit,
        offset: _offset,
      ),
    );
    if (mounted && revision == _loadRevision) {
      setState(() => _tags = page.availableTags);
    }
    return page;
  }

  void _applyFilters() {
    if (_from != null && _through != null && _from!.isAfter(_through!)) {
      setState(() => _invalidDates = true);
      return;
    }
    _invalidDates = false;
    _reload(reset: true);
  }

  Future<void> _pickDate(bool start) async {
    final date = await showDatePicker(
      context: context,
      initialDate: (start ? _from : _through) ?? DateTime.now(),
      firstDate: DateTime(1970),
      lastDate: DateTime.now(),
    );
    if (date != null && mounted) {
      setState(() {
        if (start) {
          _from = date;
        } else {
          _through = date;
        }
        _invalidDates = false;
      });
    }
  }

  void _reload({bool reset = false}) => setState(() {
    if (reset) _offset = 0;
    _future = _load();
  });
  @override
  void dispose() {
    _search.dispose();
    _quiz.dispose();
    super.dispose();
  }

  void _open(Study study, {bool author = false}) {
    final id = Uri.encodeComponent(study.id);
    final generation = study.latestGeneration;
    final pending = _pendingByQuiz[study.quizId];
    final terminalJob =
        generation != null &&
        !generation.isActive &&
        generation.status != 'completed';
    if (!author &&
        study.quizId.isNotEmpty &&
        (study.isQuizActive || (pending != null && terminalJob))) {
      _navigate(
        pending == null
            ? '/v1/quizzes/${Uri.encodeComponent(study.quizId)}?take=true'
            : '/v1/attempts/${Uri.encodeComponent(pending.id)}',
      );
    } else if (!author &&
        generation != null &&
        generation.status != 'completed') {
      _navigate('/v1/generations/${Uri.encodeComponent(generation.id)}');
    } else if (study.canAdoptDraft ||
        (study.canEditQuiz && (author || study.isQuizDraft))) {
      _navigate('/v1/studies/$id/questions');
    } else if (!author && study.quizId.isNotEmpty) {
      _navigate(
        pending == null
            ? '/v1/quizzes/${Uri.encodeComponent(study.quizId)}?take=true'
            : '/v1/attempts/${Uri.encodeComponent(pending.id)}',
      );
    } else {
      _navigate('/v1/studies/$id');
    }
  }

  String _primaryLabel(Study study) {
    final generation = study.latestGeneration;
    final pending = _pendingByQuiz.containsKey(study.quizId);
    final terminalJob =
        generation != null &&
        !generation.isActive &&
        generation.status != 'completed';
    if (study.quizId.isNotEmpty &&
        (study.isQuizActive || (pending && terminalJob))) {
      return pending ? 'workspaceResumeAttempt' : 'workspaceOpenAssessment';
    }
    if (study.latestGeneration != null &&
        study.latestGeneration!.status != 'completed') {
      return 'generationProgressTitle';
    }
    if ((study.isQuizDraft && study.canEditQuiz) || study.canAdoptDraft) {
      return 'quizContinueDraft';
    }
    if (study.quizId.isNotEmpty) {
      return _pendingByQuiz.containsKey(study.quizId)
          ? 'workspaceResumeAttempt'
          : 'workspaceOpenAssessment';
    }
    return 'workspaceContinueSetup';
  }

  Future<void> _rename(Study study) async {
    final controller = TextEditingController(text: study.name);
    final value = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.tr('editStudy')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 200,
          decoration: InputDecoration(labelText: context.tr('studyName')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(context.tr('close')),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(c, controller.text.trim());
              }
            },
            child: Text(context.tr('saveChanges')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    try {
      await _api.rename(study.id, value);
      if (mounted) _reload();
    } catch (e) {
      if (mounted) _failure(e);
    }
  }

  void _failure(Object e) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(context.tr('workspaceUnavailableBody'))),
  );
  Future<void> _delete(Set<String> ids) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.tr('delete')),
        content: Text(context.tr('workspaceDeleteStudyBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(context.tr('close')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(context.tr('delete')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    var failed = false;
    for (final id in ids) {
      try {
        await _api.delete(id);
        _selected.remove(id);
      } catch (_) {
        failed = true;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _selecting = _selected.isNotEmpty;
      _offset = 0;
      _future = _load();
    });
    if (failed) _failure(const StudyApiException(503));
  }

  @override
  Widget build(BuildContext context) => WorkspacePage(
    children: [
      WorkspaceHeading(
        title: context.tr('myStudiesTitle'),
        subtitle: context.tr('workspaceStudiesIntro'),
        actions: [
          FilledButton.icon(
            onPressed: () => _navigate('/v1/studies/new'),
            icon: const Icon(Icons.add),
            label: Text(context.tr('quizCreate')),
          ),
        ],
      ),
      FutureBuilder<AttemptHistoryPage>(
        future: _pending,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: LinearProgressIndicator(),
            );
          }
          if (snapshot.hasError) {
            return WorkspaceFailure(
              currentPath: '/v1/studies',
              error: snapshot.error,
              onRetry: () => setState(() {
                _pending = _loadPending();
              }),
            );
          }
          final page = snapshot.data!;
          if (page.items.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.tr('workspacePendingAttempts'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    for (final item in page.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              item.quizTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              workspaceDate(
                                context,
                                DateTime.fromMillisecondsSinceEpoch(
                                  item.startedAt * 1000,
                                  isUtc: true,
                                ),
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () => NavigationService.go(
                                '/v1/attempts/${Uri.encodeComponent(item.id)}',
                              ),
                              child: Text(context.tr('workspaceResumeAttempt')),
                            ),
                          ],
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => NavigationService.go(
                          '/v1/history?status=in_progress',
                        ),
                        child: Text(context.tr('attemptHistory')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _search,
                onSubmitted: (_) => _applyFilters(),
                decoration: InputDecoration(
                  labelText: context.tr('searchStudiesHint'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: context.tr('applyFilters'),
                    onPressed: _applyFilters,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final status in <String?>[null, 'draft', 'active'])
                    _buildStatusFilterChip(context, status),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _selecting = !_selecting;
                      _selected.clear();
                    }),
                    icon: Icon(_selecting ? Icons.close : Icons.checklist),
                    label: Text(
                      context.tr(_selecting ? 'cancel' : 'selectStudiesAction'),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _advanced = !_advanced),
                    icon: Icon(_advanced ? Icons.expand_less : Icons.tune),
                    label: Text(context.tr('workspaceMoreFilters')),
                  ),
                  if (_selecting)
                    OutlinedButton.icon(
                      onPressed: _selected.isEmpty || _busy
                          ? null
                          : () => _delete(Set.of(_selected)),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(
                        '${context.tr('deleteSelectedAction')} (${_selected.length})',
                      ),
                    ),
                ],
              ),
              if (_advanced) ...[
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, bounds) => Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: bounds.maxWidth < 480 ? bounds.maxWidth : 220,
                        child: TextField(
                          controller: _quiz,
                          decoration: InputDecoration(
                            labelText: context.tr('quizIdFilter'),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: bounds.maxWidth < 480 ? bounds.maxWidth : 220,
                        child: DropdownButtonFormField<String>(
                          initialValue: _tag,
                          decoration: InputDecoration(
                            labelText: context.tr('tagFilter'),
                          ),
                          items: [
                            DropdownMenuItem<String>(
                              value: null,
                              child: Text(context.tr('allTags')),
                            ),
                            for (final tag in _tags)
                              DropdownMenuItem(
                                value: tag.slug,
                                child: Text(tag.label),
                              ),
                            if (_tag != null &&
                                !_tags.any((t) => t.slug == _tag))
                              DropdownMenuItem(value: _tag, child: Text(_tag!)),
                          ],
                          onChanged: (v) => setState(() => _tag = v),
                        ),
                      ),
                      _dateControl(
                        'createdHistoryFrom',
                        _from,
                        () => _pickDate(true),
                        () => setState(() => _from = null),
                      ),
                      _dateControl(
                        'createdHistoryTo',
                        _through,
                        () => _pickDate(false),
                        () => setState(() => _through = null),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _applyFilters,
                      child: Text(context.tr('applyFilters')),
                    ),
                    TextButton(
                      onPressed: () {
                        _search.clear();
                        _quiz.clear();
                        setState(() {
                          _from = _through = null;
                          _status = _tag = null;
                          _invalidDates = false;
                        });
                        _reload(reset: true);
                      },
                      child: Text(context.tr('workspaceClearFilters')),
                    ),
                  ],
                ),
                if (_invalidDates)
                  Text(
                    context.tr('invalidDateRange'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      FutureBuilder<StudyHistoryPage>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const WorkspaceLoading();
          }
          if (snapshot.hasError) {
            return WorkspaceFailure(
              currentPath: '/v1/studies',
              error: snapshot.error,
              onRetry: _reload,
            );
          }
          final page = snapshot.data!;
          if (page.items.isEmpty) {
            final filtered =
                _search.text.trim().isNotEmpty || _status != null;
            return WorkspaceMessage(
              icon: Icons.folder_open,
              visualState: filtered
                  ? AsodyaVisualState.emptySearch
                  : AsodyaVisualState.emptyProjects,
              title: context.tr(
                filtered ? 'workspaceNoMatches' : 'workspaceNoStudies',
              ),
              body: context.tr('workspaceNoStudiesBody'),
            );
          }
          return Column(
            children: [
              for (final study in page.items) _row(study),
              WorkspacePagination(
                offset: page.offset,
                count: page.items.length,
                total: page.total,
                onPrevious: _offset == 0
                    ? null
                    : () {
                        _offset = (_offset - _limit).clamp(0, 1 << 30);
                        _reload();
                      },
                onNext: page.offset + page.items.length >= page.total
                    ? null
                    : () {
                        _offset += _limit;
                        _reload();
                      },
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _dateControl(
    String label,
    DateTime? value,
    VoidCallback pick,
    VoidCallback clear,
  ) => SizedBox(
    width: 220,
    child: InputDecorator(
      decoration: InputDecoration(labelText: context.tr(label)),
      child: Row(
        children: [
          Expanded(
            child: TextButton.icon(
              onPressed: pick,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(
                value == null
                    ? context.tr('chooseDate')
                    : workspaceDate(context, value),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (value != null)
            IconButton(
              tooltip: context.tr('clearDate'),
              onPressed: clear,
              icon: const Icon(Icons.clear),
            ),
        ],
      ),
    ),
  );

  Widget _buildStatusFilterChip(BuildContext context, String? status) {
    final semantic = SemanticPalette.of(context);
    final selected = _status == status;
    final Color? selectedColor = switch (status) {
      'draft' => semantic.infoBg,
      'active' => semantic.positiveBg,
      _ => null,
    };
    final Color? selectedFg = switch (status) {
      'draft' => semantic.info,
      'active' => semantic.positive,
      _ => null,
    };
    final Color? selectedBorder = switch (status) {
      'draft' => semantic.infoBorder,
      'active' => semantic.positiveBorder,
      _ => null,
    };
    return ChoiceChip(
      key: ValueKey('study-status-chip-${status ?? 'all'}'),
      label: Text(
        status == null
            ? context.tr('allStatuses')
            : _studyStatus(context, status),
      ),
      selected: selected,
      selectedColor: selectedColor,
      checkmarkColor: selectedFg,
      labelStyle: selected && selectedFg != null
          ? TextStyle(color: selectedFg, fontWeight: FontWeight.w600)
          : null,
      side: selected && selectedBorder != null
          ? BorderSide(color: selectedBorder)
          : null,
      onSelected: (_) => setState(() {
        _status = status;
        _offset = 0;
        _future = _load();
      }),
    );
  }

  _StudyCardVisual _cardVisual(
    BuildContext context,
    Study study,
    String primaryKey,
  ) {
    final theme = Theme.of(context);
    final semantic = SemanticPalette.of(context);
    final onAccent = theme.brightness == Brightness.dark
        ? const Color(0xFF0F172A)
        : Colors.white;
    if (primaryKey == 'workspaceResumeAttempt') {
      return _StudyCardVisual(
        leadingIcon: Icons.play_circle_outline,
        badgeIcon: Icons.play_circle_outline,
        badgeLabel: context.tr('attemptInProgress'),
        accent: semantic.warning,
        surface: semantic.warningBg,
        border: semantic.warningBorder,
        buttonIcon: Icons.play_circle_outline,
        buttonForeground: onAccent,
      );
    }
    final effective = study.effectiveStatus;
    if (effective == 'generating' || primaryKey == 'generationProgressTitle') {
      return _StudyCardVisual(
        leadingIcon: Icons.pending_actions,
        badgeIcon: Icons.pending_actions,
        badgeLabel: _studyStatus(context, 'generating'),
        accent: semantic.info,
        surface: semantic.infoBg,
        border: semantic.infoBorder,
        buttonIcon: Icons.auto_awesome,
        buttonForeground: onAccent,
      );
    }
    if (effective == 'draft' ||
        primaryKey == 'quizContinueDraft' ||
        primaryKey == 'workspaceContinueSetup') {
      return _StudyCardVisual(
        leadingIcon: Icons.edit_note_outlined,
        badgeIcon: Icons.edit_note_outlined,
        badgeLabel: _studyStatus(context, 'draft'),
        accent: semantic.info,
        surface: semantic.infoBg,
        border: semantic.infoBorder,
        buttonIcon: Icons.edit_outlined,
        buttonForeground: onAccent,
      );
    }
    return _StudyCardVisual(
      leadingIcon: Icons.check_circle_outline,
      badgeIcon: Icons.check_circle_outline,
      badgeLabel: _studyStatus(context, 'active'),
      accent: semantic.positive,
      surface: semantic.positiveBg,
      border: semantic.positiveBorder,
      buttonIcon: Icons.play_arrow_rounded,
      buttonForeground: onAccent,
    );
  }

  Widget _row(Study study) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final primaryKey = _primaryLabel(study);
    final visual = _cardVisual(context, study, primaryKey);
    final expanded = _expandedIds.contains(study.id);

    final showMenuAuthor =
        (study.canEditQuiz || study.canAdoptDraft) &&
        primaryKey != 'quizContinueDraft';
    final showMenuTake =
        study.isQuizActive &&
        study.quizId.isNotEmpty &&
        primaryKey != 'workspaceOpenAssessment';
    final showMenuGeneration =
        study.latestGeneration != null &&
        primaryKey != 'generationProgressTitle';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AsodyaCard(
        key: ValueKey('study-card-${study.id}'),
        accentEdge: AsodyaAccentEdge.left,
        accentColor: visual.accent,
        maxWidth: null,
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final summary = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_selecting)
                  Checkbox(
                    value: _selected.contains(study.id),
                    onChanged: _busy
                        ? null
                        : (v) => setState(() {
                            v == true
                                ? _selected.add(study.id)
                                : _selected.remove(study.id);
                          }),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 14, top: 2),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: visual.surface,
                        borderRadius: AsodyaRadius.controlBorder,
                        border: Border.all(color: visual.border),
                      ),
                      child: Icon(
                        visual.leadingIcon,
                        color: visual.accent,
                        size: 18,
                      ),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        study.name.isEmpty
                            ? context.tr('workspaceUntitled')
                            : study.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _StudyStatusPill(
                            key: ValueKey('study-status-badge-${study.id}'),
                            icon: visual.badgeIcon,
                            label: visual.badgeLabel,
                            foreground: visual.accent,
                            background: visual.surface,
                            border: visual.border,
                          ),
                          if (study.answerKnowledgeKnown)
                            _StudyStatusPill(
                              key: ValueKey('study-practice-badge-${study.id}'),
                              icon: Icons.warning_amber_rounded,
                              label: context.tr('studyPracticeModeBadge'),
                              foreground: semantic.warning,
                              background: semantic.warningBg,
                              border: semantic.warningBorder,
                            ),
                          Text(
                            workspaceDate(context, study.createdAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: ValueKey('study-expand-${study.id}'),
                  tooltip: context.tr(
                    expanded ? 'studyHideDetails' : 'studyShowDetails',
                  ),
                  onPressed: () => setState(() {
                    if (expanded) {
                      _expandedIds.remove(study.id);
                    } else {
                      _expandedIds.add(study.id);
                    }
                  }),
                  icon: AnimatedRotation(
                    turns: expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: const Icon(Icons.keyboard_arrow_down),
                  ),
                ),
                PopupMenuButton<String>(
                  key: ValueKey('study-menu-${study.id}'),
                  tooltip: context.tr('workspaceManage'),
                  onSelected: (v) {
                    if (v == 'rename') _rename(study);
                    if (v == 'delete') _delete({study.id});
                    if (v == 'author') _open(study, author: true);
                    if (v == 'generation' && study.latestGeneration != null) {
                      _navigate(
                        '/v1/generations/${Uri.encodeComponent(study.latestGeneration!.id)}',
                      );
                    }
                    if (v == 'take') {
                      NavigationService.go(
                        '/v1/quizzes/${Uri.encodeComponent(study.quizId)}?take=true',
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    if (showMenuAuthor)
                      PopupMenuItem(
                        value: 'author',
                        child: Text(context.tr('quizContinueDraft')),
                      ),
                    if (showMenuTake)
                      PopupMenuItem(
                        value: 'take',
                        child: Text(context.tr('workspaceOpenQuiz')),
                      ),
                    if (showMenuGeneration)
                      PopupMenuItem(
                        value: 'generation',
                        child: Text(context.tr('generationProgressTitle')),
                      ),
                    PopupMenuItem(
                      value: 'rename',
                      child: Text(context.tr('editStudy')),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      enabled: !_busy,
                      child: Text(context.tr('delete')),
                    ),
                  ],
                ),
              ],
            );

            final action = FilledButton.icon(
              key: ValueKey('study-primary-action-${study.id}'),
              onPressed: _busy ? null : () => _open(study),
              style: FilledButton.styleFrom(
                backgroundColor: visual.accent,
                foregroundColor: visual.buttonForeground,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
              ),
              icon: Icon(visual.buttonIcon, size: 18),
              label: Text(context.tr(primaryKey)),
            );

            final narrow =
                bounds.maxWidth <
                650 *
                    (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(
                      1,
                      3,
                    );

            final topRow = narrow
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      summary,
                      const SizedBox(height: 14),
                      Align(alignment: Alignment.centerRight, child: action),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: summary),
                      const SizedBox(width: 16),
                      action,
                    ],
                  );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                topRow,
                ClipRect(
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    alignment: Alignment.topCenter,
                    child: expanded
                        ? _buildExpandedDetails(context, study, semantic)
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildExpandedDetails(
    BuildContext context,
    Study study,
    SemanticPalette semantic,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasBreakdown =
        study.aiQuestionCount > 0 || study.creatorQuestionCount > 0;
    final breakdown = hasBreakdown
        ? context
              .tr('studyStatAiCreatorBreakdown')
              .replaceAll('{ai}', '${study.aiQuestionCount}')
              .replaceAll('{creator}', '${study.creatorQuestionCount}')
        : null;
    final isPractice = study.answerKnowledgeKnown;
    return Container(
      key: ValueKey('study-details-${study.id}'),
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _StudyMiniStatTile(
                icon: Icons.description_outlined,
                label: context.tr('studyStatFiles'),
                value: '${study.sourceCount}',
                accent: semantic.info,
                surface: semantic.infoBg,
                border: semantic.infoBorder,
              ),
              _StudyMiniStatTile(
                icon: Icons.quiz_outlined,
                label: context.tr('studyStatQuestions'),
                value: '${study.questionCount}',
                caption: breakdown,
                accent: scheme.primary,
                surface: scheme.primary.withValues(alpha: 0.08),
                border: scheme.primary.withValues(alpha: 0.24),
              ),
              _StudyMiniStatTile(
                icon: Icons.history,
                label: context.tr('studyStatAttempts'),
                value: '${study.attemptCount}',
                accent: scheme.onSurfaceVariant,
                surface: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                border: scheme.outlineVariant,
              ),
              _StudyMiniStatTile(
                icon: isPractice
                    ? Icons.warning_amber_rounded
                    : Icons.verified_outlined,
                label: context.tr('studyStatCertificate'),
                value: context.tr(
                  isPractice
                      ? 'studyPracticeModeBadge'
                      : 'studyCertificateEligible',
                ),
                accent: isPractice ? semantic.warning : semantic.positive,
                surface: isPractice ? semantic.warningBg : semantic.positiveBg,
                border: isPractice
                    ? semantic.warningBorder
                    : semantic.positiveBorder,
              ),
              _StudyMiniStatTile(
                icon: Icons.schedule,
                label: context.tr('studyStatUpdated'),
                value: workspaceDate(
                  context,
                  study.updatedAt ?? study.createdAt,
                ),
                accent: scheme.onSurfaceVariant,
                surface: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                border: scheme.outlineVariant,
              ),
            ],
          ),
          if (study.description.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              study.description.trim(),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StudyCardVisual {
  const _StudyCardVisual({
    required this.leadingIcon,
    required this.badgeIcon,
    required this.badgeLabel,
    required this.accent,
    required this.surface,
    required this.border,
    required this.buttonIcon,
    required this.buttonForeground,
  });

  final IconData leadingIcon;
  final IconData badgeIcon;
  final String badgeLabel;
  final Color accent;
  final Color surface;
  final Color border;
  final IconData buttonIcon;
  final Color buttonForeground;
}

class _StudyStatusPill extends StatelessWidget {
  const _StudyStatusPill({
    super.key,
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
    required this.border,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AsodyaRadius.tagBorder,
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StudyMiniStatTile extends StatelessWidget {
  const _StudyMiniStatTile({
    required this.icon,
    required this.label,
    required this.value,
    this.caption,
    required this.accent,
    required this.surface,
    required this.border,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? caption;
  final Color accent;
  final Color surface;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 136),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AsodyaRadius.cardBorder,
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(
              caption!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _studyStatus(BuildContext context, String status) => switch (status) {
  'draft' => context.tr('studyStatus_draft'),
  'active' => context.tr('studyStatus_active'),
  'generating' => context.tr('studyStatus_generating'),
  'completed' => context.tr('attemptCompleted'),
  'expired' => context.tr('studyStatus_expired'),
  _ => context.tr('unavailable'),
};
