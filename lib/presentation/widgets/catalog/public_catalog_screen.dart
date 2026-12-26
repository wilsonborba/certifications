import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/public_catalog_service.dart';

class PublicCatalogScreen extends StatefulWidget {
  const PublicCatalogScreen({super.key, this.service});
  final PublicCatalogService? service;
  @override
  State<PublicCatalogScreen> createState() => _PublicCatalogScreenState();
}

class _PublicCatalogScreenState extends State<PublicCatalogScreen> {
  late final service = widget.service ?? PublicCatalogService();
  final search = TextEditingController();
  int offset = 0;
  late Future<Map<String, dynamic>> page = service.list();
  void load({int? next}) => setState(() {
    offset = next ?? 0;
    page = service.list(q: search.text, offset: offset);
  });
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AsodyaSpacing.contentMaxWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AsodyaSpacing.formMaxWidth,
                  ),
                  child: TextField(
                    controller: search,
                    onSubmitted: (_) => load(),
                    decoration: InputDecoration(
                      labelText: context.tr('workspaceCatalogSearch'),
                      suffixIcon: IconButton(
                        tooltip: context.tr('search'),
                        icon: const AsodyaIcon(AsodyaIcons.search, size: 18),
                        onPressed: () => load(),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: FutureBuilder<Map<String, dynamic>>(
                  future: page,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return CatalogFailure(
                        error: snapshot.error,
                        onRetry: () => load(next: offset),
                      );
                    }
                    final items = (snapshot.data?['items'] as List? ?? [])
                        .cast<Map<String, dynamic>>();
                    final total =
                        (snapshot.data?['total'] as num?)?.toInt() ?? 0;
                    if (items.isEmpty) {
                      return AsodyaEmptyState(
                        state: AsodyaVisualState.emptySearch,
                        title: context.tr('workspaceNoMatches'),
                      );
                    }
                    return Column(
                      children: [
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, bounds) {
                              final columns = bounds.maxWidth >= 960
                                  ? 3
                                  : bounds.maxWidth >= 640
                                  ? 2
                                  : 1;
                              return GridView.builder(
                                itemCount: items.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: columns,
                                      mainAxisExtent: 230,
                                      crossAxisSpacing: 16,
                                      mainAxisSpacing: 16,
                                    ),
                                itemBuilder: (context, index) {
                                  final item = items[index];
                                  return AsodyaCard(
                                    accentEdge: AsodyaAccentEdge.top,
                                    accentColor: colors.brandPurple,
                                    maxWidth: null,
                                    padding: const EdgeInsets.all(18),
                                    onTap: () => NavigationService.go(
                                      '/v1/quizzes/${Uri.encodeComponent(item['id'] as String)}',
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${item['title'] ?? ''}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const SizedBox(height: 10),
                                        Expanded(
                                          child: Text(
                                            '${item['description'] ?? ''}',
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color: colors.inkMuted,
                                                ),
                                          ),
                                        ),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            AsodyaBadge(
                                              label: context.trParams(
                                                'workspaceQuestionCount',
                                                {
                                                  'count':
                                                      '${item['question_count'] ?? 0}',
                                                },
                                              ),
                                              tone: AsodyaBadgeTone.neutral,
                                            ),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  context.tr(
                                                    'workspaceOpenQuiz',
                                                  ),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelMedium
                                                      ?.copyWith(
                                                        color:
                                                            colors.brandPurple,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                                const SizedBox(width: 4),
                                                AsodyaIcon(
                                                  AsodyaIcons.chevronRight,
                                                  size: 14,
                                                  color: colors.brandPurple,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: context.tr('previous'),
                              onPressed: offset == 0
                                  ? null
                                  : () => load(
                                      next: (offset - 20).clamp(0, total),
                                    ),
                              icon: const AsodyaIcon(
                                AsodyaIcons.chevronLeft,
                                size: 18,
                              ),
                            ),
                            Text(
                              '${offset + 1}-${offset + items.length} / $total',
                              style: AsodyaTypography.monoStyle(
                                fontSize: 13,
                                color: colors.inkMuted,
                              ),
                            ),
                            IconButton(
                              tooltip: context.tr('next'),
                              onPressed: offset + items.length >= total
                                  ? null
                                  : () => load(next: offset + 20),
                              icon: const AsodyaIcon(
                                AsodyaIcons.chevronRight,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PublicQuizPresentationScreen extends StatefulWidget {
  const PublicQuizPresentationScreen({
    required this.quizId,
    this.service,
    super.key,
  });
  final String quizId;
  final PublicCatalogService? service;
  @override
  State<PublicQuizPresentationScreen> createState() =>
      _PublicQuizPresentationScreenState();
}

class _PublicQuizPresentationScreenState
    extends State<PublicQuizPresentationScreen> {
  late final service = widget.service ?? PublicCatalogService();
  late Future<Map<String, dynamic>> quiz = service.quiz(widget.quizId);

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    return FutureBuilder<Map<String, dynamic>>(
      future: quiz,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return CatalogFailure(
            error: snapshot.error,
            onRetry: () {
              final next = service.quiz(widget.quizId);
              setState(() {
                quiz = next;
              });
            },
          );
        }
        final data = snapshot.data!;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: AsodyaCard(
                accentEdge: AsodyaAccentEdge.left,
                accentColor: colors.brandPurple,
                maxWidth: null,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${data['title'] ?? ''}',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${data['description'] ?? ''}',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AsodyaBadge(
                      label: context.trParams('workspaceQuestionCount', {
                        'count': '${data['question_count'] ?? 0}',
                      }),
                      tone: AsodyaBadgeTone.info,
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          icon: const AsodyaIcon(AsodyaIcons.play, size: 16),
                          label: Text(context.tr('startQuiz')),
                          onPressed: () => NavigationService.go(
                            '/v1/quizzes/${Uri.encodeComponent(widget.quizId)}?take=true',
                          ),
                        ),
                        OutlinedButton.icon(
                          icon: const AsodyaIcon(
                            AsodyaIcons.chartBar,
                            size: 16,
                          ),
                          onPressed: () => NavigationService.go(
                            '/v1/quizzes/${Uri.encodeComponent(widget.quizId)}/statistics',
                          ),
                          label: Text(context.tr('workspaceQuizStatistics')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('workspaceQuizPresentationNotice'),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: colors.inkMuted),
                    ),
                    if ((data['study_material'] as List? ?? []).isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Divider(height: 1, color: colors.border),
                      const SizedBox(height: 16),
                      Text(
                        context.tr('workspaceStudyMaterial'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      for (final material in (data['study_material'] as List))
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            '${material['source_kind']} \u00B7 ${(material['citation_refs'] as List? ?? []).join(', ')}',
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class CatalogFailure extends StatelessWidget {
  const CatalogFailure({this.error, required this.onRetry, super.key});
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AsodyaEmptyState(
    state: error is CatalogException &&
            (error as CatalogException).statusCode == 404
        ? AsodyaVisualState.emptySearch
        : AsodyaVisualState.offline,
    title: context.tr(
      error is CatalogException &&
              (error as CatalogException).statusCode == 404
          ? 'workspaceQuizUnavailable'
          : 'workspaceUnavailableBody',
    ),
    primaryAction: FilledButton(
      onPressed: onRetry,
      child: Text(context.tr('retry')),
    ),
  );
}
