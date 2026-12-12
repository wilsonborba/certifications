import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/prepared_study_destination.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/on_quiz_wizard.dart';

/// Resolves the saved owner's state before choosing a study continuation.
class PreparedStudyEntry extends StatefulWidget {
  const PreparedStudyEntry({required this.studyId, this.resolver, super.key});
  final String studyId;
  final PreparedStudyDestinationResolver? resolver;
  @override
  State<PreparedStudyEntry> createState() => _PreparedStudyEntryState();
}

class _PreparedStudyEntryState extends State<PreparedStudyEntry> {
  late final resolver = widget.resolver ?? PreparedStudyDestinationResolver();
  late Future<PreparedStudyDestination> result = resolver.resolve(
    widget.studyId,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<PreparedStudyDestination>(
    future: result,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final value = snapshot.data!;
      switch (value.kind) {
        case PreparedStudyDestinationKind.configuration:
          return OnQuizWizardScreen(
            studyId: value.studyId!,
            onGenerate: () {},
            launchIntent: value.launchIntent,
          );
        case PreparedStudyDestinationKind.generationProgress:
        case PreparedStudyDestinationKind.assessment:
        case PreparedStudyDestinationKind.resumeAttempt:
          return CanonicalEntry(path: value.path!);
        case PreparedStudyDestinationKind.authenticationRequired:
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              NavigationService.requireSignIn(
                '/v1/studies/${Uri.encodeComponent(widget.studyId)}',
              );
            }
          });
          return const Center(child: CircularProgressIndicator());
        case PreparedStudyDestinationKind.choice:
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr('incomingStudyChoose'),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () =>
                          NavigationService.go(value.path!, replace: true),
                      child: Text(context.tr('workspaceOpenAssessment')),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => NavigationService.go(
                        '/v1/studies/${Uri.encodeComponent(value.studyId!)}/questions',
                        replace: true,
                      ),
                      child: Text(context.tr('incomingStudyEdit')),
                    ),
                  ],
                ),
              ),
            ),
          );
        case PreparedStudyDestinationKind.notAccessible:
        case PreparedStudyDestinationKind.unavailable:
          final denied =
              value.kind == PreparedStudyDestinationKind.notAccessible;
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.tr(
                    denied ? 'workspaceAccessBody' : 'workspaceUnavailableBody',
                  ),
                ),
                if (!denied) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        result = resolver.resolve(widget.studyId);
                      });
                    },
                    child: Text(context.tr('retry')),
                  ),
                ],
              ],
            ),
          );
      }
    },
  );
}
