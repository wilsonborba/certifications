import 'dart:async';

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/domain/models/public_question_catalog.dart';
import 'package:certifications/domain/services/public_question_api_service.dart';
import 'package:certifications/presentation/components/quiz/question_visual_spec_view.dart';
import 'package:certifications/presentation/components/search/live_search_field.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/presentation/components/workspace/workspace_content.dart';
import 'package:flutter/material.dart';

/// Dedicated full-width screen for searching, filtering, and selecting
/// answer-free public questions to reuse in a draft quiz.
class PublicQuestionPickerScreen extends StatefulWidget {
  const PublicQuestionPickerScreen({
    super.key,
    required this.studyId,
    this.studyTitle,
    this.publicQuestionService,
    this.pageSize = 12,
  });

  final String studyId;
  final String? studyTitle;
  final PublicQuestionApiService? publicQuestionService;
  final int pageSize;

  @override
  State<PublicQuestionPickerScreen> createState() =>
      _PublicQuestionPickerScreenState();
}

class _PublicQuestionPickerScreenState
    extends State<PublicQuestionPickerScreen> {
  static const int _maxSelectable = 50;

  late final PublicQuestionApiService _service =
      widget.publicQuestionService ?? PublicQuestionApiService();
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedVersionIds = {};
  final Map<String, PublicQuestionCatalogItem> _selectedPreviews = {};

  PublicQuestionCatalogPage? _page;
  String? _languageFilter;
  String? _originFilter;
  String? _errorKey;
  bool _loading = true;
  bool _reusing = false;
  Timer? _debounce;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_search(offset: 0));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _revision++;
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      unawaited(_search(offset: 0));
      return;
    }
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _errorKey = null;
    });
    _debounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_fetch(query: trimmed, offset: 0, revision: revision));
    });
  }

  Future<void> _search({required int offset}) {
    _debounce?.cancel();
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _errorKey = null;
    });
    return _fetch(
      query: _searchController.text.trim(),
      offset: offset,
      revision: revision,
    );
  }

  Future<void> _fetch({
    required String query,
    required int offset,
    required int revision,
  }) async {
    try {
      final result = await _service.search(
        query: query.isEmpty ? null : query,
        language: _languageFilter,
        origin: _originFilter,
        limit: widget.pageSize,
        offset: offset,
      );
      if (!mounted || revision != _revision) return;
      setState(() {
        _page = result;
        _errorKey = null;
      });
    } on FormatException {
      if (!mounted || revision != _revision) return;
      setState(() {
        _page = null;
        _errorKey = 'questionResponseInvalid';
      });
    } catch (_) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _page = null;
        _errorKey = 'questionLoadError';
      });
    } finally {
      if (mounted && revision == _revision) {
        setState(() => _loading = false);
      }
    }
  }

  void _toggleSelection(PublicQuestionCatalogItem item) {
    if (_reusing) return;
    final id = item.questionVersionId;
    setState(() {
      if (_selectedVersionIds.contains(id)) {
        _selectedVersionIds.remove(id);
        _selectedPreviews.remove(id);
      } else if (_selectedVersionIds.length < _maxSelectable) {
        _selectedVersionIds.add(id);
        _selectedPreviews[id] = item;
      }
    });
  }

  void _clearSelection() {
    if (_reusing) return;
    setState(() {
      _selectedVersionIds.clear();
      _selectedPreviews.clear();
    });
  }

  Future<void> _reuseSelected() async {
    if (_selectedVersionIds.isEmpty ||
        _selectedVersionIds.length > _maxSelectable ||
        _reusing) {
      return;
    }
    setState(() => _reusing = true);
    try {
      final result = await _service.reuseSelected(
        studyId: widget.studyId,
        questionVersionIds: _selectedVersionIds.toList(growable: false),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              context.trParams('questionReuseResult', {
                'added': '${result.addedCount}',
                'present': '${result.alreadyPresentCount}',
              }),
            ),
          ),
        );
      _selectedVersionIds.clear();
      _selectedPreviews.clear();
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        await Navigator.of(context).pushReplacementNamed(
          '/v1/studies/${Uri.encodeComponent(widget.studyId)}/questions',
        );
      }
    } on FormatException {
      if (mounted) {
        _showError(context.tr('questionResponseInvalid'));
      }
    } catch (_) {
      if (mounted) {
        _showError(context.tr('errorGeneric'));
      }
    } finally {
      if (mounted) setState(() => _reusing = false);
    }
  }

  void _backToCompose() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(false);
    } else {
      Navigator.of(context).pushReplacementNamed(
        '/v1/studies/${Uri.encodeComponent(widget.studyId)}/questions',
      );
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 600 ? 16.0 : 28.0;

    return Scaffold(
      appBar: WorkspaceShellScope.contains(context)
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: context.tr('backToComposeQuiz'),
                onPressed: _backToCompose,
                icon: const Icon(Icons.arrow_back),
              ),
              title: Text(context.tr('reusePublicQuestions')),
            ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1360),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              width < 600 ? 16 : 24,
              horizontalPadding,
              _selectedVersionIds.isNotEmpty ? 120 : 32,
            ),
            children: [
              _buildHeader(context, theme, scheme, semantic),
              const SizedBox(height: 16),
              _buildSearchAndFilterBar(context, theme, scheme, semantic),
              const SizedBox(height: 20),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: LinearProgressIndicator(),
                ),
              if (_errorKey != null && !_loading)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: semantic.negative),
                        const SizedBox(width: 12),
                        Expanded(child: Text(context.tr(_errorKey!))),
                        TextButton(
                          onPressed: () => _search(offset: _page?.offset ?? 0),
                          child: Text(context.tr('retry')),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_page != null && !_loading) ...[
                if (_page!.items.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.search_off_outlined,
                            size: 36,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            context.tr('publicQuestionNoResults'),
                            style: theme.textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  _buildResponsiveGrid(_page!.items),
                  const SizedBox(height: 20),
                  _buildPaginationBar(context, _page!),
                ],
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: _selectedVersionIds.isEmpty
          ? null
          : _buildSelectionBar(context, theme, scheme, semantic),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
    SemanticPalette semantic,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          TextButton.icon(
            key: const Key('public-picker-back-button'),
            onPressed: _backToCompose,
            icon: const Icon(Icons.arrow_back, size: 18),
            label: Text(context.tr('backToComposeQuiz')),
            style: TextButton.styleFrom(
              foregroundColor: scheme.onSurface,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
          Container(
            key: const Key('public-picker-privacy-badge'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: semantic.positiveBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: semantic.positiveBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.visibility_off_outlined,
                  size: 16,
                  color: semantic.positive,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    context.tr('publicQuestionCertPrivacyBadge'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.positive,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        context.tr('reusePublicQuestions'),
        style: theme.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        widget.studyTitle != null && widget.studyTitle!.isNotEmpty
            ? '${widget.studyTitle!} · ${context.tr('reusePublicQuestionsBody')}'
            : context.tr('reusePublicQuestionsBody'),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    ],
  );

  Widget _buildSearchAndFilterBar(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
    SemanticPalette semantic,
  ) {
    final total = _page?.total;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final wide = bounds.maxWidth >= 820;
            final searchWidget = LiveSearchField(
              fieldKey: const Key('public-question-search'),
              clearButtonKey: const Key('clear-public-question-search'),
              clearTooltip: context.tr('clearFilters'),
              controller: _searchController,
              hintText: context.tr('searchPublicQuestions'),
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              onSubmitted: (_) => _search(offset: 0),
            );
            final languageDropdown = SizedBox(
              width: wide ? 220 : double.infinity,
              child: DropdownButtonFormField<String?>(
                key: const Key('public-question-language-filter'),
                initialValue: _languageFilter,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr('language'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(context.tr('publicQuestionAllLanguages')),
                  ),
                  const DropdownMenuItem<String?>(
                    value: 'en',
                    child: Text('English'),
                  ),
                  const DropdownMenuItem<String?>(
                    value: 'pt-BR',
                    child: Text('Português'),
                  ),
                  const DropdownMenuItem<String?>(
                    value: 'th',
                    child: Text('ไทย'),
                  ),
                ],
                onChanged: (value) {
                  if (value == _languageFilter) return;
                  setState(() => _languageFilter = value);
                  unawaited(_search(offset: 0));
                },
              ),
            );
            final originDropdown = SizedBox(
              width: wide ? 200 : double.infinity,
              child: DropdownButtonFormField<String?>(
                key: const Key('public-question-origin-filter'),
                initialValue: _originFilter,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr('originFilterLabel'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(context.tr('publicQuestionAllOrigins')),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'generated_with_cortex',
                    child: Text(context.tr('publicQuestionOriginAi')),
                  ),
                  DropdownMenuItem<String?>(
                    value: 'supplied_by_creator',
                    child: Text(context.tr('publicQuestionOriginCreator')),
                  ),
                ],
                onChanged: (value) {
                  if (value == _originFilter) return;
                  setState(() => _originFilter = value);
                  unawaited(_search(offset: 0));
                },
              ),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: searchWidget),
                      const SizedBox(width: 12),
                      languageDropdown,
                      const SizedBox(width: 12),
                      originDropdown,
                    ],
                  )
                else ...[
                  searchWidget,
                  const SizedBox(height: 12),
                  languageDropdown,
                  const SizedBox(height: 12),
                  originDropdown,
                ],
                if (total != null && !_loading) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: semantic.infoBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          context.trParams('publicQuestionTotalMatches', {
                            'count': workspaceCount(context, total),
                          }),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: semantic.info,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildResponsiveGrid(List<PublicQuestionCatalogItem> items) =>
      LayoutBuilder(
        builder: (context, bounds) {
          final columns = bounds.maxWidth >= 1120
              ? 3
              : bounds.maxWidth >= 720
              ? 2
              : 1;
          if (columns == 1) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 16),
                  _buildQuestionCard(context, items[i]),
                ],
              ],
            );
          }
          final rows = <Widget>[];
          for (var start = 0; start < items.length; start += columns) {
            final rowItems = items.sublist(
              start,
              (start + columns).clamp(0, items.length),
            );
            rows.add(
              Padding(
                padding: EdgeInsets.only(top: start == 0 ? 0 : 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var col = 0; col < columns; col++) ...[
                      if (col > 0) const SizedBox(width: 16),
                      Expanded(
                        child: col < rowItems.length
                            ? _buildQuestionCard(context, rowItems[col])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          );
        },
      );

  Widget _buildQuestionCard(
    BuildContext context,
    PublicQuestionCatalogItem item,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final selected = _selectedVersionIds.contains(item.questionVersionId);
    final disabled =
        _reusing || (!selected && _selectedVersionIds.length >= _maxSelectable);
    final isAi = item.origin == 'generated_with_cortex';

    return Card(
      key: ValueKey('public-question-${item.questionVersionId}'),
      color: selected ? scheme.primary.withValues(alpha: 0.05) : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: disabled ? null : () => _toggleSelection(item),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: selected,
                    onChanged: disabled ? null : (_) => _toggleSelection(item),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _MetaPill(
                          label: item.quizTitle,
                          background: scheme.surfaceContainerHigh,
                          foreground: scheme.onSurface,
                        ),
                        _MetaPill(
                          label: item.language.toUpperCase(),
                          background: scheme.surfaceContainerLow,
                          foreground: scheme.onSurfaceVariant,
                          border: scheme.outlineVariant,
                        ),
                        _MetaPill(
                          label: context.tr(
                            isAi
                                ? 'publicQuestionOriginAi'
                                : 'publicQuestionOriginCreator',
                          ),
                          background: isAi
                              ? semantic.infoBg
                              : scheme.surfaceContainerLow,
                          foreground: isAi
                              ? semantic.info
                              : scheme.onSurfaceVariant,
                          border: isAi
                              ? semantic.infoBorder
                              : scheme.outlineVariant,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                item.prompt,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (item.visualSpec != null) ...[
                const SizedBox(height: 12),
                QuestionVisualSpecView(
                  visualSpec: item.visualSpec!,
                  compact: true,
                ),
              ],
              const SizedBox(height: 12),
              for (final option in item.alternatives)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Icon(
                          Icons.radio_button_unchecked,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          option,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaginationBar(
    BuildContext context,
    PublicQuestionCatalogPage page,
  ) {
    final currentPage = (page.offset ~/ page.limit) + 1;
    final total = page.total;
    final totalPages = total != null
        ? ((total + page.limit - 1) ~/ page.limit).clamp(1, 1 << 20)
        : (page.hasMore ? currentPage + 1 : currentPage);
    final pageNumbers = _visiblePageNumbers(currentPage, totalPages);

    final startItem = page.offset + 1;
    final endItem = page.offset + page.items.length;
    final summary = total != null
        ? context.trParams('publicQuestionShowingRangeOfTotal', {
            'start': workspaceCount(context, startItem),
            'end': workspaceCount(context, endItem),
            'total': workspaceCount(context, total),
          })
        : context.trParams('publicQuestionShowingRange', {
            'start': workspaceCount(context, startItem),
            'end': workspaceCount(context, endItem),
          });

    return Card(
      key: const Key('public-question-pagination'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              summary,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  key: const Key('public-pagination-prev'),
                  onPressed: page.offset == 0
                      ? null
                      : () => _search(
                          offset: (page.offset - page.limit).clamp(0, 1 << 30),
                        ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(40, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: Text(context.tr('previousPage')),
                ),
                for (final entry in pageNumbers)
                  if (entry == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text('...'),
                    )
                  else if (entry == currentPage)
                    FilledButton(
                      key: ValueKey('public-pagination-page-$entry'),
                      onPressed: () {},
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(40, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: Text('$entry'),
                    )
                  else
                    OutlinedButton(
                      key: ValueKey('public-pagination-page-$entry'),
                      onPressed: () =>
                          _search(offset: (entry - 1) * page.limit),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(40, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        foregroundColor: Theme.of(
                          context,
                        ).colorScheme.onSurface,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text('$entry'),
                    ),
                OutlinedButton(
                  key: const Key('public-pagination-next'),
                  onPressed: !page.hasMore
                      ? null
                      : () => _search(offset: page.offset + page.limit),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(40, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: Text(context.tr('nextPage')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<int?> _visiblePageNumbers(int current, int total) {
    if (total <= 7) {
      return [for (var i = 1; i <= total; i++) i];
    }
    final pages = <int?>[1];
    final windowStart = (current - 1).clamp(2, total - 1);
    final windowEnd = (current + 1).clamp(2, total - 1);
    if (windowStart > 2) pages.add(null);
    for (var i = windowStart; i <= windowEnd; i++) {
      pages.add(i);
    }
    if (windowEnd < total - 1) pages.add(null);
    pages.add(total);
    return pages;
  }

  Widget _buildSelectionBar(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
    SemanticPalette semantic,
  ) => Material(
    key: const Key('public-question-selection-bar'),
    color: scheme.surface,
    elevation: 6,
    child: Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_selectedPreviews.isNotEmpty) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final item in _selectedPreviews.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InputChip(
                              label: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 220,
                                ),
                                child: Text(
                                  item.prompt,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              onDeleted: _reusing
                                  ? null
                                  : () => _toggleSelection(item),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      context.trParams('publicQuestionSelectedCount', {
                        'count': '${_selectedVersionIds.length}',
                      }),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          key: const Key('clear-selected-public-questions'),
                          onPressed: _reusing ? null : _clearSelection,
                          child: Text(context.tr('clearSelection')),
                        ),
                        FilledButton.icon(
                          key: const Key('reuse-selected-questions'),
                          onPressed: _reusing ? null : _reuseSelected,
                          icon: _reusing
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.playlist_add),
                          label: Text(
                            context.trParams('publicQuestionAddToDraft', {
                              'count': '${_selectedVersionIds.length}',
                            }),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    required this.background,
    required this.foreground,
    this.border,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? border;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(999),
      border: border == null ? null : Border.all(color: border!),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: foreground,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
