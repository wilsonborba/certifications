import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';

/// One creation entry, with deliberate choices for how to compose a draft.
class QuizCreationEntry extends StatelessWidget {
  const QuizCreationEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final choices = [
      (
        'quizCreateAi',
        'quizCreateAiDescription',
        Icons.auto_awesome,
        'assessment',
        'quizCreateAiAction',
      ),
      (
        'quizCreateManual',
        'quizCreateManualDescription',
        Icons.edit_note,
        'authoring',
        'quizCreateManualAction',
      ),
      (
        'quizCreateHybrid',
        'quizCreateHybridDescription',
        Icons.layers_outlined,
        'hybrid',
        'quizCreateHybridAction',
      ),
    ];
    final body = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              context.tr('quizCreateDescription'),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 840 ? 3 : 1;
                final width =
                    (constraints.maxWidth - (columns - 1) * 16) / columns;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final choice in choices)
                      SizedBox(
                        width: width,
                        child: Card.outlined(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  choice.$3,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  context.tr(choice.$1),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 8),
                                Text(context.tr(choice.$2)),
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: () => Navigator.pushNamed(
                                    context,
                                    '/v1/studies/new?intent=${choice.$4}',
                                  ),
                                  child: Text(context.tr(choice.$5)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
    return WorkspaceShellScope.contains(context)
        ? body
        : Scaffold(
            appBar: AppBar(title: Text(context.tr('quizCreate'))),
            body: body,
          );
  }
}
