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
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1280),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            TextField(
              controller: search,
              onSubmitted: (_) => load(),
              decoration: InputDecoration(
                labelText: context.tr('workspaceCatalogSearch'),
                suffixIcon: IconButton(
                  tooltip: context.tr('search'),
                  icon: const Icon(Icons.search),
                  onPressed: () => load(),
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
                  final total = (snapshot.data?['total'] as num?)?.toInt() ?? 0;
                  if (items.isEmpty) {
                    return Center(
                      child: Text(context.tr('workspaceNoMatches')),
                    );
                  }
                  return Column(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, bounds) {
                            final columns = bounds.maxWidth >= 1000
                                ? 3
                                : bounds.maxWidth >= 650
                                ? 2
                                : 1;
                            return GridView.builder(
                              itemCount: items.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisExtent: 250,
                                    crossAxisSpacing: 16,
                                    mainAxisSpacing: 16,
                                  ),
                              itemBuilder: (context, index) {
                                final item = items[index];
                                return Card(
                                  child: InkWell(
                                    onTap: () => NavigationService.go(
                                      '/v1/quizzes/${Uri.encodeComponent(item['id'] as String)}',
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${item['title'] ?? ''}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleLarge,
                                          ),
                                          const SizedBox(height: 12),
                                          Expanded(
                                            child: Text(
                                              '${item['description'] ?? ''}',
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            context.trParams(
                                              'workspaceQuestionCount',
                                              {
                                                'count':
                                                    '${item['question_count'] ?? 0}',
                                              },
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            context.tr('workspaceOpenQuiz'),
                                            style: TextStyle(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: context.tr('previous'),
                            onPressed: offset == 0
                                ? null
                                : () =>
                                      load(next: (offset - 20).clamp(0, total)),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Text(
                            '${offset + 1}–${offset + items.length} / $total',
                          ),
                          IconButton(
                            tooltip: context.tr('next'),
                            onPressed: offset + items.length >= total
                                ? null
                                : () => load(next: offset + 20),
                            icon: const Icon(Icons.chevron_right),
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
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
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
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${data['title'] ?? ''}',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                Text('${data['description'] ?? ''}'),
                const SizedBox(height: 16),
                Text(
                  context.trParams('workspaceQuestionCount', {
                    'count': '${data['question_count'] ?? 0}',
                  }),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: Text(context.tr('startQuiz')),
                  onPressed: () => NavigationService.go(
                    '/v1/quizzes/${Uri.encodeComponent(widget.quizId)}?take=true',
                  ),
                ),
                const SizedBox(height: 16),
                Text(context.tr('workspaceQuizPresentationNotice')),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => NavigationService.go(
                    '/v1/quizzes/${Uri.encodeComponent(widget.quizId)}/statistics',
                  ),
                  child: Text(context.tr('workspaceQuizStatistics')),
                ),
                if ((data['study_material'] as List? ?? []).isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    context.tr('workspaceStudyMaterial'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (final material in (data['study_material'] as List))
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        '${material['source_kind']} · ${(material['citation_refs'] as List? ?? []).join(', ')}',
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class CatalogFailure extends StatelessWidget {
  const CatalogFailure({this.error, required this.onRetry, super.key});
  final Object? error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.tr(
              error is CatalogException &&
                      (error as CatalogException).statusCode == 404
                  ? 'workspaceQuizUnavailable'
                  : 'workspaceUnavailableBody',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: Text(context.tr('retry'))),
        ],
      ),
    ),
  );
}
