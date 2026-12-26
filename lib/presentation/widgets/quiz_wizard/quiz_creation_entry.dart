import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:flutter/material.dart';

/// One creation entry with deliberate choices for composing a draft, using
/// crisp Asodya v3 cards with asymmetric `0px` top accent stripes.
class QuizCreationEntry extends StatelessWidget {
  const QuizCreationEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AsodyaThemeExtension.of(context).colors;
    final choices = [
      (
        'quizCreateAi',
        'quizCreateAiDescription',
        AsodyaIcons.spark,
        'assessment',
        'quizCreateAiAction',
        colors.brandPurple,
      ),
      (
        'quizCreateManual',
        'quizCreateManualDescription',
        AsodyaIcons.edit,
        'authoring',
        'quizCreateManualAction',
        colors.brandCyan,
      ),
      (
        'quizCreateHybrid',
        'quizCreateHybridDescription',
        AsodyaIcons.layers,
        'hybrid',
        'quizCreateHybridAction',
        colors.brandGreen,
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
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: colors.inkMuted),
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
                        child: AsodyaCard(
                          accentEdge: AsodyaAccentEdge.top,
                          accentColor: choice.$6,
                          maxWidth: null,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AsodyaIcon(
                                choice.$3,
                                size: 22,
                                color: choice.$6,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                context.tr(choice.$1),
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                context.tr(choice.$2),
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: colors.inkMuted),
                              ),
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
