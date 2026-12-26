import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/presentation/components/workspace/workspace_content.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/attempt_review.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/models/public_quiz_statistics.dart';
import 'package:certifications/domain/services/public_quiz_statistics_api_service.dart';
import 'package:certifications/presentation/components/attachment/app_bar.dart';
import 'package:certifications/domain/services/certificate_verification_api_service.dart';
import 'package:certifications/presentation/components/certificates/certificate_issue_card.dart';
import 'package:flutter/material.dart';
import 'package:certifications/domain/services/attempt_visual_service.dart';
import 'package:certifications/presentation/components/quiz/attempt_question_visuals.dart';
import 'package:certifications/presentation/components/quiz/question_visual_spec_view.dart';
import 'package:intl/intl.dart';
import 'package:reports_view/reports_view.dart';

String _localizedDecimal(BuildContext context, num value) => NumberFormat(
  '0.0',
  Localizations.localeOf(context).languageCode,
).format(value);

String _localizedCount(BuildContext context, num value) =>
    NumberFormat.decimalPattern(
      Localizations.localeOf(context).languageCode,
    ).format(value);

class AttemptHistoryScreen extends StatefulWidget {
  const AttemptHistoryScreen({this.api, this.initialStatus, super.key});
  final AttemptReviewApiService? api;
  final AttemptHistoryStatus? initialStatus;
  @override
  State<AttemptHistoryScreen> createState() => _AttemptHistoryScreenState();
}

class _AttemptHistoryScreenState extends State<AttemptHistoryScreen> {
  late final _api = widget.api ?? AttemptReviewApiService();
  final _search = TextEditingController();
  final _quiz = TextEditingController();
  final _tag = TextEditingController();
  static const _pageSize = 20;
  int _offset = 0;
  late AttemptHistoryStatus? _status = widget.initialStatus;
  DateTime? _startedFrom;
  DateTime? _startedTo;
  bool _invalidDateRange = false;
  bool _advanced = false;
  late Future<AttemptHistoryPage> _future = _load();

  Future<AttemptHistoryPage> _load() => _api.listAttempts(
    AttemptHistoryQuery(
      q: _search.text.trim().isEmpty ? null : _search.text.trim(),
      status: _status,
      quizId: _quiz.text.trim().isEmpty ? null : _quiz.text.trim(),
      tag: _tag.text.trim().isEmpty ? null : _tag.text.trim(),
      startedFrom: AttemptHistoryQuery.startOfLocalDateSeconds(_startedFrom),
      startedTo: AttemptHistoryQuery.endOfLocalDateSeconds(_startedTo),
      limit: _pageSize,
      offset: _offset,
    ),
  );

  void _apply() {
    if (_startedFrom != null &&
        _startedTo != null &&
        DateTime(
          _startedFrom!.year,
          _startedFrom!.month,
          _startedFrom!.day,
        ).isAfter(
          DateTime(_startedTo!.year, _startedTo!.month, _startedTo!.day),
        )) {
      setState(() => _invalidDateRange = true);
      return;
    }
    setState(() {
      _invalidDateRange = false;
      _offset = 0;
      _future = _load();
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? _startedFrom : _startedTo;
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(1970),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startedFrom = picked;
      } else {
        _startedTo = picked;
      }
      _invalidDateRange = false;
    });
  }

  void _move(int delta) => setState(() {
    _offset = (_offset + delta * _pageSize).clamp(0, 1 << 30);
    _future = _load();
  });

  void _setCompletedFilter(bool selected) {
    setState(() {
      _status = selected ? AttemptHistoryStatus.completed : null;
      _offset = 0;
      _future = _load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _quiz.dispose();
    _tag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WorkspacePage(
    children: [
      WorkspaceHeading(
        title: context.tr('attemptHistory'),
        subtitle: context.tr('workspaceHistoryIntro'),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _search,
                onSubmitted: (_) => _apply(),
                decoration: InputDecoration(
                  labelText: context.tr('searchHistory'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: context.tr('applyFilters'),
                    onPressed: _apply,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    label: Text(context.tr('attemptInProgress')),
                    selected: _status == AttemptHistoryStatus.inProgress,
                    onSelected: (selected) => setState(() {
                      _status = selected
                          ? AttemptHistoryStatus.inProgress
                          : null;
                      _offset = 0;
                      _future = _load();
                    }),
                  ),
                  FilterChip(
                    label: Text(context.tr('completedAttempts')),
                    selected: _status == AttemptHistoryStatus.completed,
                    onSelected: _setCompletedFilter,
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _advanced = !_advanced),
                    icon: Icon(_advanced ? Icons.expand_less : Icons.tune),
                    label: Text(context.tr('workspaceMoreFilters')),
                  ),
                  TextButton(
                    onPressed: () {
                      _search.clear();
                      _quiz.clear();
                      _tag.clear();
                      setState(() {
                        _startedFrom = _startedTo = null;
                        _status = null;
                      });
                      _apply();
                    },
                    child: Text(context.tr('workspaceClearFilters')),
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
                        child: TextField(
                          controller: _tag,
                          decoration: InputDecoration(
                            labelText: context.tr('tagFilter'),
                          ),
                        ),
                      ),
                      _HistoryDateFilter(
                        label: context.tr('historyFrom'),
                        value: _startedFrom,
                        onPick: () => _pickDate(isStart: true),
                        onClear: () => setState(() => _startedFrom = null),
                      ),
                      _HistoryDateFilter(
                        label: context.tr('historyThrough'),
                        value: _startedTo,
                        onPick: () => _pickDate(isStart: false),
                        onClear: () => setState(() => _startedTo = null),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: _apply,
                    child: Text(context.tr('applyFilters')),
                  ),
                ),
              ],
              if (_invalidDateRange)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    context.tr('invalidDateRange'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      FutureBuilder<AttemptHistoryPage>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const WorkspaceLoading();
          }
          if (snapshot.hasError) {
            return WorkspaceFailure(
              currentPath: '/v1/history',
              error: snapshot.error,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          final page = snapshot.data!;
          if (page.items.isEmpty) {
            final noFilters =
                _search.text.isEmpty &&
                _status == null &&
                _quiz.text.isEmpty &&
                _tag.text.isEmpty &&
                _startedFrom == null &&
                _startedTo == null;
            return WorkspaceMessage(
              icon: Icons.history,
              visualState: noFilters
                  ? AsodyaVisualState.emptyTasks
                  : AsodyaVisualState.emptySearch,
              title: context.tr(
                noFilters ? 'workspaceNoAttempts' : 'workspaceNoMatches',
              ),
              body: context.tr('workspaceNoAttemptsBody'),
              actions: [
                OutlinedButton(
                  onPressed: () => NavigationService.go('/v1/catalog'),
                  child: Text(context.tr('workspaceBrowseQuizzes')),
                ),
              ],
            );
          }
          return Column(
            children: [
              LayoutBuilder(
                builder: (context, bounds) {
                  if (bounds.maxWidth < 900) {
                    return Column(
                      children: [
                        for (final item in page.items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: AsodyaCard(
                              accentEdge: AsodyaAccentEdge.left,
                              accentColor: _attemptStatusAccent(
                                context,
                                item.status,
                              ),
                              maxWidth: null,
                              padding: EdgeInsets.zero,
                              child: _HistoryRow(item: item),
                            ),
                          ),
                      ],
                    );
                  }
                  final colors = AsodyaThemeExtension.of(context).colors;
                  return Card(
                    child: SizedBox(
                      width: double.infinity,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          dataRowMinHeight: 72,
                          dataRowMaxHeight: double.infinity,
                          columns: [
                            DataColumn(label: Text(context.tr('quizTitle'))),
                            DataColumn(label: Text(context.tr('historyFrom'))),
                            DataColumn(
                              label: Container(
                                padding: const EdgeInsets.only(left: 14),
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(color: colors.border),
                                  ),
                                ),
                                child: Text(context.tr('createdHistoryStatus')),
                              ),
                            ),
                            DataColumn(label: Text(context.tr('score'))),
                            const DataColumn(label: Text('')),
                          ],
                          rows: [
                            for (final item in page.items)
                              DataRow(
                                cells: [
                                  DataCell(
                                    SizedBox(
                                      width: 240,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.quizTitle,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                          if (item.attemptSequence != null)
                                            Text(
                                              context.trParams(
                                                'attemptSequenceNumber',
                                                {
                                                  'sequence': _localizedCount(
                                                    context,
                                                    item.attemptSequence!,
                                                  ),
                                                },
                                              ),
                                            ),
                                          if (item.previousAttemptScorePct !=
                                              null)
                                            Text(
                                              context.trParams(
                                                'attemptPreviousScore',
                                                {
                                                  'score': _localizedDecimal(
                                                    context,
                                                    item.previousAttemptScorePct!,
                                                  ),
                                                },
                                              ),
                                            ),
                                          if (item.scoreChangePercentagePoints !=
                                              null)
                                            Text(
                                              context.trParams(
                                                'attemptScoreChangePoints',
                                                {
                                                  'change': _localizedDecimal(
                                                    context,
                                                    item.scoreChangePercentagePoints!,
                                                  ),
                                                },
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      workspaceDate(
                                        context,
                                        DateTime.fromMillisecondsSinceEpoch(
                                          item.startedAt * 1000,
                                          isUtc: true,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.only(left: 14),
                                      decoration: BoxDecoration(
                                        border: Border(
                                          left: BorderSide(
                                            color: colors.border,
                                          ),
                                        ),
                                      ),
                                      child: AsodyaBadge(
                                        label: context.tr(
                                          item.status == 'completed'
                                              ? 'attemptCompleted'
                                              : item.status == 'in_progress'
                                              ? 'attemptInProgress'
                                              : item.status == 'abandoned'
                                              ? 'workspaceAttemptAbandoned'
                                              : 'unavailable',
                                        ),
                                        tone: _attemptStatusTone(item.status),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      item.scorePct == null
                                          ? context.tr('unavailable')
                                          : '${_localizedDecimal(context, item.scorePct!)}%',
                                    ),
                                  ),
                                  DataCell(_AttemptAction(item: item)),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              WorkspacePagination(
                offset: page.offset,
                count: page.items.length,
                total: page.total,
                onPrevious: _offset == 0 ? null : () => _move(-1),
                onNext: page.offset + page.items.length >= page.total
                    ? null
                    : () => _move(1),
              ),
            ],
          );
        },
      ),
    ],
  );
}

class _HistoryDateFilter extends StatelessWidget {
  const _HistoryDateFilter({
    required this.label,
    required this.value,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final dateLabel = value == null
        ? context.tr('chooseDate')
        : MaterialLocalizations.of(context).formatMediumDate(value!);
    return SizedBox(
      width: 220,
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Row(
          children: [
            Expanded(
              child: TextButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(dateLabel, overflow: TextOverflow.ellipsis),
              ),
            ),
            if (value != null)
              IconButton(
                tooltip: context.tr('clearDate'),
                onPressed: onClear,
                icon: const Icon(Icons.clear),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttemptAction extends StatelessWidget {
  const _AttemptAction({required this.item});
  final AttemptHistoryItem item;
  @override
  Widget build(BuildContext context) =>
      item.status == 'completed' || item.status == 'in_progress'
      ? TextButton(
          onPressed: () => NavigationService.go(
            '/v1/attempts/${Uri.encodeComponent(item.id)}${item.status == 'completed' ? '/results' : ''}',
          ),
          child: Text(
            context.tr(
              item.status == 'completed'
                  ? 'workspaceReviewResults'
                  : 'workspaceResumeAttempt',
            ),
          ),
        )
      : const SizedBox.shrink();
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item});
  final AttemptHistoryItem item;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          item.quizTitle,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            Text(
              workspaceDate(
                context,
                DateTime.fromMillisecondsSinceEpoch(
                  item.startedAt * 1000,
                  isUtc: true,
                ),
              ),
            ),
            Text(
              context.tr(
                item.status == 'completed'
                    ? 'attemptCompleted'
                    : item.status == 'in_progress'
                    ? 'attemptInProgress'
                    : item.status == 'abandoned'
                    ? 'workspaceAttemptAbandoned'
                    : 'unavailable',
              ),
            ),
            Text(
              item.scorePct == null
                  ? context.tr('unavailable')
                  : '${_localizedDecimal(context, item.scorePct!)}%',
            ),
          ],
        ),
        if (item.attemptSequence != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              context.trParams('attemptSequenceNumber', {
                'sequence': _localizedCount(context, item.attemptSequence!),
              }),
            ),
          ),
        if (item.previousAttemptScorePct != null)
          Text(
            context.trParams('attemptPreviousScore', {
              'score': _localizedDecimal(
                context,
                item.previousAttemptScorePct!,
              ),
            }),
          ),
        if (item.scoreChangePercentagePoints != null)
          Text(
            context.trParams('attemptScoreChangePoints', {
              'change': _localizedDecimal(
                context,
                item.scoreChangePercentagePoints!,
              ),
            }),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: _AttemptAction(item: item),
        ),
      ],
    ),
  );
}

class AttemptResultsScreen extends StatefulWidget {
  const AttemptResultsScreen({
    required this.attemptId,
    this.api,
    this.certificateService,
    this.visualService,
    super.key,
  });
  final String attemptId;
  final AttemptReviewApiService? api;
  final CertificateVerificationApiService? certificateService;
  final AttemptVisualService? visualService;
  @override
  State<AttemptResultsScreen> createState() => _AttemptResultsScreenState();
}

class _AttemptResultsScreenState extends State<AttemptResultsScreen> {
  late Future<AttemptResults> _future = _load();
  late final _visuals = widget.visualService ?? AttemptVisualService();
  @override
  void dispose() {
    if (widget.visualService == null) _visuals.close();
    super.dispose();
  }

  Future<AttemptResults> _load() =>
      (widget.api ?? AttemptReviewApiService()).getResults(widget.attemptId);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: WorkspaceShellScope.contains(context)
        ? null
        : AttachmentAppBar(title: context.tr('resultsReview')),
    endDrawer: WorkspaceShellScope.contains(context)
        ? null
        : const AttachmentSideMenu(),
    body: FutureBuilder<AttemptResults>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.tr('errorGeneric')),
                TextButton(
                  onPressed: () => setState(() {
                    _future = _load();
                  }),
                  child: Text(context.tr('retry')),
                ),
              ],
            ),
          );
        }
        final result = snapshot.data!;
        final screenWidth = MediaQuery.sizeOf(context).width;
        final horizontalPadding = screenWidth < 600 ? 16.0 : 28.0;
        final hasStats = [
          'overall',
          'generated_with_cortex',
          'supplied_by_creator',
        ].any((group) => result.stats[group] is Map<String, dynamic>);

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final wideHero = bounds.maxWidth >= 960;
                final scoreCard = _ScoreSummaryCard(result: result);
                final certificateCard = result.status == 'completed'
                    ? CertificateIssueCard(
                        attemptId: widget.attemptId,
                        service: widget.certificateService,
                      )
                    : null;

                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    screenWidth < 600 ? 16 : 24,
                    horizontalPadding,
                    32,
                  ),
                  children: [
                    if (certificateCard != null && wideHero)
                      Row(
                        key: const Key('results-hero-row'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: scoreCard),
                          const SizedBox(width: 20),
                          Expanded(flex: 7, child: certificateCard),
                        ],
                      )
                    else ...[
                      scoreCard,
                      if (certificateCard != null) ...[
                        const SizedBox(height: 16),
                        certificateCard,
                      ],
                    ],
                    if (hasStats) ...[
                      const SizedBox(height: 20),
                      _ResultStats(values: result.stats),
                    ],
                    if (result.questions.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text(
                        context.tr('resultsQuestionReviewTitle'),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (var i = 0; i < result.questions.length; i++)
                        _ResultQuestion(
                          index: i + 1,
                          question: result.questions[i],
                          attemptId: widget.attemptId,
                          visualService: _visuals,
                        ),
                    ],
                    const SizedBox(height: 16),
                    _ActivitySummary(values: result.activitySummary),
                  ],
                );
              },
            ),
          ),
        );
      },
    ),
  );
}

class _ScoreSummaryCard extends StatelessWidget {
  const _ScoreSummaryCard({required this.result});
  final AttemptResults result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final pct = result.scorePct;
    final (accent, badgeBg, badgeBorder) = pct == null
        ? (scheme.onSurface, scheme.surfaceContainerHigh, scheme.outlineVariant)
        : pct >= 70
        ? (semantic.positive, semantic.positiveBg, semantic.positiveBorder)
        : pct >= 50
        ? (semantic.warning, semantic.warningBg, semantic.warningBorder)
        : (semantic.negative, semantic.negativeBg, semantic.negativeBorder);

    return Card(
      key: const Key('results-score-card'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  context.tr('resultsScoreSummaryTitle'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (result.status == 'completed')
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: AsodyaRadius.tagBorder,
                      border: Border.all(color: badgeBorder),
                    ),
                    child: Text(
                      context.tr('attemptCompleted'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              pct == null
                  ? context.tr('unavailable')
                  : '${_localizedDecimal(context, pct)}%',
              style: theme.textTheme.displaySmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${_localizedCount(context, result.scoreCorrect)} / ${_localizedCount(context, result.scoreTotal)}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultQuestion extends StatelessWidget {
  const _ResultQuestion({
    required this.index,
    required this.question,
    required this.attemptId,
    required this.visualService,
  });
  final String attemptId;
  final AttemptVisualService visualService;
  final int index;
  final AttemptResultQuestion question;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final hasSpec = question.visualSpec != null;
    final hasLegacyVisuals = !hasSpec && question.visuals.isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '$index. ${question.prompt}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: question.isCorrect
                        ? semantic.positiveBg
                        : semantic.negativeBg,
                    borderRadius: AsodyaRadius.tagBorder,
                    border: Border.all(
                      color: question.isCorrect
                          ? semantic.positiveBorder
                          : semantic.negativeBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        question.isCorrect
                            ? Icons.check_circle_outline
                            : Icons.cancel_outlined,
                        size: 15,
                        color: question.isCorrect
                            ? semantic.positive
                            : semantic.negative,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        context.tr(
                          question.isCorrect
                              ? 'resultsCorrectBadge'
                              : 'resultsIncorrectBadge',
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: question.isCorrect
                              ? semantic.positive
                              : semantic.negative,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (hasSpec) ...[
              QuestionVisualSpecView(visualSpec: question.visualSpec!),
              const SizedBox(height: 16),
            ] else if (hasLegacyVisuals) ...[
              AttemptQuestionVisuals(
                attemptId: attemptId,
                questionVersionId: question.questionVersionId,
                visuals: question.visuals,
                service: visualService,
                returnPath:
                    '/v1/attempts/${Uri.encodeComponent(attemptId)}/results',
              ),
              const SizedBox(height: 16),
            ],
            for (final option in question.alternatives)
              _OptionLine(option: option, question: question),
            if (question.explanation?.isNotEmpty == true) ...[
              const SizedBox(height: 14),
              Container(
                key: ValueKey('result-explanation-${question.questionId}'),
                decoration: BoxDecoration(
                  color: semantic.infoBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: semantic.infoBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(width: 4, color: semantic.info),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr('explanation'),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: semantic.info,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                question.explanation!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (question.citationRef?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SelectableText(
                      question.citationRef!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionLine extends StatelessWidget {
  const _OptionLine({required this.option, required this.question});
  final dynamic option;
  final AttemptResultQuestion question;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final map = option is Map<String, dynamic>
        ? option as Map<String, dynamic>
        : const <String, dynamic>{};
    final id = (map['id'] ?? map['option_id'])?.toString();
    final label = (map['text'] ?? map['label'] ?? map['content'] ?? '')
        .toString();
    final selected = id != null && id == question.selectedOptionId;
    final correct = id != null && id == question.correctId;

    final Color background;
    final Color border;
    final Color iconColor;
    final IconData icon;
    if (correct) {
      background = semantic.positiveBg;
      border = semantic.positiveBorder;
      iconColor = semantic.positive;
      icon = Icons.check_circle_rounded;
    } else if (selected) {
      background = semantic.negativeBg;
      border = semantic.negativeBorder;
      iconColor = semantic.negative;
      icon = Icons.cancel_rounded;
    } else {
      background = scheme.surfaceContainerLow;
      border = scheme.outlineVariant.withValues(alpha: 0.7);
      iconColor = scheme.onSurfaceVariant;
      icon = Icons.radio_button_unchecked;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: correct || selected
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: scheme.onSurface,
                  ),
                ),
                if (selected)
                  _OptionTag(
                    label: context.tr('yourAnswer'),
                    foreground: correct ? semantic.positive : semantic.negative,
                    border: correct
                        ? semantic.positiveBorder
                        : semantic.negativeBorder,
                  ),
                if (correct)
                  _OptionTag(
                    label: context.tr('answerKey'),
                    foreground: semantic.positive,
                    border: semantic.positiveBorder,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTag extends StatelessWidget {
  const _OptionTag({
    required this.label,
    required this.foreground,
    required this.border,
  });

  final String label;
  final Color foreground;
  final Color border;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
      borderRadius: AsodyaRadius.tagBorder,
      border: Border.all(color: border),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: foreground,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _ActivitySummary extends StatelessWidget {
  const _ActivitySummary({required this.values});
  final Map<String, dynamic> values;

  static const _metricLabels = [
    ('focus_lost_count', 'certificateFocusLoss'),
    ('page_hidden_count', 'certificatePageHidden'),
    ('page_return_count', 'certificatePageReturns'),
    ('known_away_ms', 'certificateKnownAway'),
    ('reconnect_count', 'certificateReconnects'),
    ('refresh_count', 'certificateRefreshes'),
    ('unknown_gap_count', 'certificateUnknownGaps'),
  ];

  String _completenessLabel(BuildContext context) =>
      context.tr(switch (values['completeness']) {
        'complete_observed' => 'certificateCompletenessComplete',
        'partial_with_interruptions' => 'certificateCompletenessPartial',
        'no_events_recorded' => 'certificateCompletenessNoEvents',
        _ => 'certificateCompletenessUnknown',
      });

  String _metricValue(BuildContext context, String key) {
    final value = values[key];
    if (value is! num || !value.isFinite || value < 0 || value % 1 != 0) {
      return context.tr('unavailable');
    }
    if (key != 'known_away_ms') return _localizedCount(context, value);

    final seconds = value.toInt() ~/ 1000;
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    if (hours > 0) {
      return context.trParams('generationDurationHours', {
        'hours': '$hours',
        'minutes': '$minutes',
        'seconds': '$remainder',
      });
    }
    if (minutes > 0) {
      return context.trParams('generationDurationMinutes', {
        'minutes': '$minutes',
        'seconds': '$remainder',
      });
    }
    return context.trParams('generationDurationSeconds', {
      'seconds': '$remainder',
    });
  }

  @override
  Widget build(BuildContext context) {
    final disclaimer = values['disclaimer'] ?? '';
    return Card(
      child: ExpansionTile(
        title: Text(context.tr('attemptActivity')),
        subtitle: Text(
          '${context.tr('certificateCompleteness')}: '
          '${_completenessLabel(context)} · $disclaimer',
        ),
        children: [
          for (final (key, label) in _metricLabels)
            ListTile(
              title: Text(context.tr(label)),
              trailing: Text(_metricValue(context, key)),
            ),
        ],
      ),
    );
  }
}

class _ResultStats extends StatelessWidget {
  const _ResultStats({required this.values});
  final Map<String, dynamic> values;

  @override
  Widget build(BuildContext context) {
    final semantic = SemanticPalette.of(context);
    final groups = [
      for (final group in [
        'overall',
        'generated_with_cortex',
        'supplied_by_creator',
      ])
        if (values[group] is Map<String, dynamic>) group,
    ];
    if (groups.isEmpty) return const SizedBox.shrink();

    Widget buildCard(String group) {
      final item = values[group] as Map<String, dynamic>;
      final pct = item['percentage'];
      final correct = item['correct'];
      final denominator = (item['total'] as num?)?.toInt() ?? 0;
      final label = context.tr(switch (group) {
        'generated_with_cortex' => 'generatedQuestions',
        'supplied_by_creator' => 'creatorQuestions',
        _ => 'overallQuestions',
      });
      final value = denominator == 0 || pct == null
          ? context.tr('noScoreSample')
          : correct is! num
          ? context.tr('unavailable')
          : '${_localizedDecimal(context, pct as num)}% · ${_localizedCount(context, correct)} / ${_localizedCount(context, denominator)}';
      final (icon, iconColor) = switch (group) {
        'generated_with_cortex' => (Icons.auto_awesome_outlined, semantic.info),
        'supplied_by_creator' => (Icons.edit_outlined, semantic.warning),
        _ => (Icons.analytics_outlined, semantic.positive),
      };
      return Card(
        key: ValueKey('result-stat-$group'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: iconColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      key: const Key('results-breakdown-grid'),
      builder: (context, bounds) {
        if (bounds.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < groups.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(child: buildCard(groups[i])),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < groups.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              buildCard(groups[i]),
            ],
          ],
        );
      },
    );
  }
}

class AttemptDashboardScreen extends StatefulWidget {
  const AttemptDashboardScreen({this.api, super.key});
  final AttemptReviewApiService? api;
  @override
  State<AttemptDashboardScreen> createState() => _AttemptDashboardScreenState();
}

class _AttemptDashboardScreenState extends State<AttemptDashboardScreen> {
  late final _api = widget.api ?? AttemptReviewApiService();
  late Future<AttemptOverview> _overview = _api.getOverview();
  late Future<AttemptHistoryPage> _activity = _api.listAttempts(
    const AttemptHistoryQuery(limit: 5),
  );
  void _reload() => setState(() {
    _overview = _api.getOverview();
    _activity = _api.listAttempts(const AttemptHistoryQuery(limit: 5));
  });
  @override
  Widget build(BuildContext context) => WorkspacePage(
    children: [
      WorkspaceHeading(
        title: context.tr('reviewDashboard'),
        subtitle: context.tr('workspaceDashboardIntro'),
        actions: [
          FilledButton.icon(
            onPressed: () => NavigationService.go('/v1/catalog'),
            icon: const Icon(Icons.play_arrow_outlined),
            label: Text(context.tr('workspaceBrowseQuizzes')),
          ),
          OutlinedButton.icon(
            onPressed: () => NavigationService.go('/v1/studies'),
            icon: const Icon(Icons.folder_outlined),
            label: Text(context.tr('workspaceManageStudies')),
          ),
        ],
      ),
      Text(
        context.tr('workspaceOverview'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      FutureBuilder<AttemptOverview>(
        future: _overview,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const WorkspaceLoading();
          }
          if (snapshot.hasError) {
            return WorkspaceFailure(
              currentPath: '/v1/dashboard',
              error: snapshot.error,
              onRetry: _reload,
            );
          }
          final v = snapshot.data!;
          final colors = AsodyaThemeExtension.of(context).colors;
          return Column(
            children: [
              LayoutBuilder(
                builder: (context, bounds) {
                  final columns = bounds.maxWidth >= 960
                      ? 4
                      : bounds.maxWidth >= 540
                      ? 2
                      : 1;
                  final width =
                      ((bounds.maxWidth - 12 * (columns - 1)) / columns).clamp(
                        0.0,
                        320.0,
                      );
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _summary(
                        context,
                        width,
                        'completedAttempts',
                        workspaceCount(context, v.completedAttemptCount),
                        AsodyaIcons.checkCircle,
                        colors.brandGreen,
                      ),
                      _summary(
                        context,
                        width,
                        'distinctQuizzesAttempted',
                        workspaceCount(context, v.distinctQuizzesAttempted),
                        AsodyaIcons.layers,
                        colors.brandPurple,
                      ),
                      _summary(
                        context,
                        width,
                        'averageScore',
                        v.allAttemptMeanScorePct == null ||
                                v.allAttemptScoreDenominator == 0
                            ? context.tr('noScoreSample')
                            : '${workspaceDecimal(context, v.allAttemptMeanScorePct!)}%',
                        AsodyaIcons.chartLine,
                        colors.brandCyan,
                        detail:
                            '${context.tr('workspaceBasedOn')} ${workspaceCount(context, v.allAttemptScoreDenominator)} ${context.tr('workspaceAttempts')}',
                      ),
                      _summary(
                        context,
                        width,
                        'createdQuizzes',
                        workspaceCount(context, v.createdQuizCount),
                        AsodyaIcons.edit,
                        colors.semantic.info.accent,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Card(
                child: ExpansionTile(
                  title: Text(context.tr('workspaceProgressDetails')),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    ListTile(
                      title: Text(context.tr('latestQuizAverage')),
                      subtitle: Text(
                        '${context.tr('workspaceBasedOn')} ${workspaceCount(context, v.latestAttemptPerQuizScoreDenominator)} ${context.tr('workspaceAttempts')}',
                      ),
                      trailing: Text(
                        v.latestAttemptPerQuizMeanScorePct == null ||
                                v.latestAttemptPerQuizScoreDenominator == 0
                            ? context.tr('unavailable')
                            : '${workspaceDecimal(context, v.latestAttemptPerQuizMeanScorePct!)}%',
                      ),
                    ),
                    ListTile(
                      title: Text(context.tr('averageCompletionTime')),
                      subtitle: Text(
                        '${context.tr('workspaceBasedOn')} ${workspaceCount(context, v.completionTimeDenominator)} ${context.tr('workspaceAttempts')}',
                      ),
                      trailing: Text(
                        v.averageCompletionTimeSeconds == null ||
                                v.completionTimeDenominator == 0
                            ? context.tr('unavailable')
                            : '${workspaceDecimal(context, v.averageCompletionTimeSeconds!)} s',
                      ),
                    ),
                    const Divider(),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        context.tr('questionProvenance'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    for (final key in [
                      'generated_from_current_selected_sources',
                      'reused_public_question_version',
                      'unclassified',
                      'combined',
                    ])
                      _ProvenanceRow(
                        name: key,
                        values:
                            (v.questionProvenance[key] as Map?)
                                ?.cast<String, dynamic>() ??
                            const {},
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      const SizedBox(height: 28),
      Row(
        children: [
          Expanded(
            child: Text(
              context.tr('workspaceActivity'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TextButton(
            onPressed: () => NavigationService.go('/v1/history'),
            child: Text(context.tr('attemptHistory')),
          ),
        ],
      ),
      const SizedBox(height: 8),
      FutureBuilder<AttemptHistoryPage>(
        future: _activity,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const WorkspaceLoading();
          }
          if (snapshot.hasError) {
            return WorkspaceFailure(
              currentPath: '/v1/dashboard',
              error: snapshot.error,
              onRetry: _reload,
            );
          }
          if (snapshot.data!.items.isEmpty) {
            return WorkspaceMessage(
              title: context.tr('workspaceNoActivity'),
              body: context.tr('workspaceNoAttemptsBody'),
              icon: Icons.play_circle_outline,
              visualState: AsodyaVisualState.emptyTasks,
            );
          }
          return Column(
            children: [
              for (final item in snapshot.data!.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AsodyaCard(
                    accentEdge: AsodyaAccentEdge.left,
                    accentColor: _attemptStatusAccent(context, item.status),
                    maxWidth: null,
                    padding: EdgeInsets.zero,
                    child: _HistoryRow(item: item),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
  Widget _summary(
    BuildContext context,
    double width,
    String label,
    String value,
    AsodyaIconData icon,
    Color accent, {
    String? detail,
  }) => SizedBox(
    width: width,
    child: AsodyaCard(
      accentEdge: AsodyaAccentEdge.left,
      accentColor: accent,
      maxWidth: null,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AsodyaIcon(icon, color: accent, size: 20),
          const SizedBox(height: 14),
          Text(
            context.tr(label),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AsodyaThemeExtension.of(context).colors.inkMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (detail != null) ...[
            const SizedBox(height: 6),
            Text(detail, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    ),
  );
}

AsodyaBadgeTone _attemptStatusTone(String status) => switch (status) {
  'completed' => AsodyaBadgeTone.success,
  'in_progress' => AsodyaBadgeTone.warning,
  'abandoned' => AsodyaBadgeTone.neutral,
  _ => AsodyaBadgeTone.neutral,
};

Color _attemptStatusAccent(BuildContext context, String status) {
  final semantic = AsodyaThemeExtension.of(context).colors.semantic;
  return switch (status) {
    'completed' => semantic.success.accent,
    'in_progress' => semantic.warning.accent,
    'abandoned' => semantic.neutral.accent,
    _ => semantic.neutral.accent,
  };
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(label),
      trailing: Text(value, textAlign: TextAlign.end),
    ),
  );
}

class _ProvenanceRow extends StatelessWidget {
  const _ProvenanceRow({required this.name, required this.values});
  final String name;
  final Map<String, dynamic> values;
  @override
  Widget build(BuildContext context) {
    final labelKey = switch (name) {
      'generated_from_current_selected_sources' => 'provenanceGenerated',
      'reused_public_question_version' => 'provenanceReused',
      'unclassified' => 'provenanceUnclassified',
      'combined' => 'provenanceCombined',
      _ => name,
    };
    final n = (values['question_count'] as num?)?.toInt() ?? 0;
    final correct = (values['correct_question_count'] as num?)?.toInt() ?? 0;
    final pct = values['correct_percentage'];
    return ListTile(
      title: Text(context.tr(labelKey)),
      subtitle: Text(
        n == 0
            ? context.tr('emptyGroup')
            : '${_localizedCount(context, correct)} / ${_localizedCount(context, n)}',
      ),
      trailing: Text(
        n == 0 || pct == null
            ? context.tr('unavailable')
            : '${_localizedDecimal(context, pct as num)}%',
      ),
    );
  }
}

class PublicQuizStatisticsScreen extends StatelessWidget {
  const PublicQuizStatisticsScreen({required this.quizId, this.api, super.key});
  final String quizId;
  final PublicQuizStatisticsApiService? api;

  @override
  Widget build(BuildContext context) =>
      _QuizStatisticsScreen(quizId: quizId, api: api, ownerOnly: false);
}

class OwnedQuizStatisticsScreen extends StatelessWidget {
  const OwnedQuizStatisticsScreen({required this.quizId, this.api, super.key});
  final String quizId;
  final PublicQuizStatisticsApiService? api;

  @override
  Widget build(BuildContext context) =>
      _QuizStatisticsScreen(quizId: quizId, api: api, ownerOnly: true);
}

class _QuizStatisticsScreen extends StatefulWidget {
  const _QuizStatisticsScreen({
    required this.quizId,
    required this.ownerOnly,
    this.api,
  });
  final String quizId;
  final bool ownerOnly;
  final PublicQuizStatisticsApiService? api;

  @override
  State<_QuizStatisticsScreen> createState() => _QuizStatisticsScreenState();
}

class _QuizStatisticsScreenState extends State<_QuizStatisticsScreen> {
  late final PublicQuizStatisticsApiService _api =
      widget.api ?? PublicQuizStatisticsApiService();
  String? _loadedLanguage;
  Future<PublicQuizStatistics>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (_loadedLanguage != language) {
      _loadedLanguage = language;
      _load(language);
    }
  }

  void _load(String language) {
    _future = widget.ownerOnly
        ? _api.getForOwnedQuiz(widget.quizId, language: language)
        : _api.getForQuiz(widget.quizId, language: language);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: WorkspaceShellScope.contains(context)
        ? null
        : AttachmentAppBar(
            currentTab: 'statistics',
            title: context.tr(
              widget.ownerOnly
                  ? 'ownedQuizStatisticsTitle'
                  : 'scoreDistribution',
            ),
          ),
    endDrawer: WorkspaceShellScope.contains(context)
        ? null
        : const AttachmentSideMenu(currentTab: 'statistics'),
    body: FutureBuilder<PublicQuizStatistics>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.tr('errorGeneric')),
                TextButton(
                  onPressed: () =>
                      setState(() => _load(_loadedLanguage ?? 'en')),
                  child: Text(context.tr('retry')),
                ),
              ],
            ),
          );
        }
        final data = snapshot.data!;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _Metric(
                  label: context.tr('completedAttempts'),
                  value: _localizedCount(context, data.completedAttemptCount),
                ),
                const SizedBox(height: 8),
                _Metric(
                  label: context.tr('distinctParticipants'),
                  value: _localizedCount(context, data.distinctParticipants),
                ),
                const SizedBox(height: 8),
                _Metric(
                  label: context.tr('averageScore'),
                  value:
                      data.averageScoreDenominator == 0 ||
                          data.averageScorePct == null
                      ? context.tr('noScoreSample')
                      : '${_localizedDecimal(context, data.averageScorePct!)}% · n=${_localizedCount(context, data.averageScoreDenominator)}',
                ),
                const SizedBox(height: 8),
                _Metric(
                  label: context.tr('averageDuration'),
                  value:
                      data.durationDenominator == 0 ||
                          data.typicalDurationSec == null
                      ? context.tr('unavailable')
                      : '${_localizedCount(context, data.typicalDurationSec!)} s · n=${_localizedCount(context, data.durationDenominator)}',
                ),
                Text(
                  context.tr(
                    widget.ownerOnly
                        ? 'ownedQuizStatisticsTitle'
                        : 'scoreDistribution',
                  ),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (data.scoreDistributionDenominator == 0)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(context.tr('noScoreSample')),
                  )
                else ...[
                  if (data.scoreDistributionView case final reportView?)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: VisualChooser.buildTemplate(
                        page: reportView.page,
                        template: reportView.template,
                        binding: reportView.binding,
                        title: reportView.template.title,
                        mode: ChartFrameMode.embed,
                        height: 380,
                        showAxisTitles: true,
                      ),
                    )
                  else
                    _ScoreDistributionTable(bands: data.scoreDistribution),
                  Text(
                    'n=${_localizedCount(context, data.scoreDistributionDenominator)}',
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  context.tr('questionProvenance'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final key in [
                  'generated_from_current_selected_sources',
                  'reused_public_question_version',
                  'unclassified',
                  'combined',
                ])
                  _ProvenanceRow(
                    name: key,
                    values:
                        data.questionProvenance[key] as Map<String, dynamic>? ??
                        const {},
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _ScoreDistributionTable extends StatelessWidget {
  const _ScoreDistributionTable({required this.bands});

  final List<ScoreDistributionBand> bands;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [
            DataColumn(label: Text(context.tr('scoreBand'))),
            DataColumn(label: Text(context.tr('attemptCount')), numeric: true),
          ],
          rows: [
            for (final band in bands)
              DataRow(
                cells: [
                  DataCell(Text(band.label)),
                  DataCell(Text(_localizedCount(context, band.count))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
