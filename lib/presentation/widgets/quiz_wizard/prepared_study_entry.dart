import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/prepared_study_destination.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/on_quiz_wizard.dart';

/// Resolves the saved owner's state before choosing a study continuation.
class PreparedStudyEntry extends StatefulWidget {
  const PreparedStudyEntry({
    required this.studyId,
    this.resolver,
    this.studyApi,
    super.key,
  });
  final String studyId;
  final StudyApiService? studyApi;
  final PreparedStudyDestinationResolver? resolver;
  @override
  State<PreparedStudyEntry> createState() => _PreparedStudyEntryState();
}

class _PreparedStudyEntryState extends State<PreparedStudyEntry> {
  late final resolver = widget.resolver ?? PreparedStudyDestinationResolver();
  late Future<PreparedStudyDestination> result = resolver.resolve(
    widget.studyId,
  );

  bool busy = false;
  String? failure;
  late final studies = widget.studyApi ?? StudyApiService();

  Future<void> _continueDraft(PreparedStudyDestination value) async {
    if (busy || !value.canContinueDraft) return;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      if (value.canAdoptDraft) {
        final adopted = await studies.adoptDraft(
          widget.studyId,
          expectedQuizVersionId: value.quizVersionId,
        );
        if (!mounted) return;
        if (!adopted.canEditQuiz) {
          throw const FormatException('Draft not editable');
        }
      }
      if (mounted) {
        NavigationService.go(
          '/v1/studies/${Uri.encodeComponent(widget.studyId)}/questions',
          replace: true,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          failure = 'quizChanged';
          result = resolver.resolve(widget.studyId);
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _finish(PreparedStudyDestination value) async {
    final version = value.quizVersionId;
    if (busy || !value.canFinalizeQuiz || version == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('quizFinishTitle')),
        content: Text(context.tr('quizFinishNotice')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('quizFinishTake')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      final finalized = await studies.finalizeQuiz(
        widget.studyId,
        expectedQuizVersionId: version,
      );
      if (!mounted) return;
      if (!finalized.isQuizActive || finalized.quizId != value.quizId) {
        throw const FormatException('Quiz not finalized');
      }
      NavigationService.go(value.path!, replace: true);
    } catch (_) {
      if (mounted) {
        setState(() {
          failure = 'quizChanged';
          result = resolver.resolve(widget.studyId);
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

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
                    if (value.canTake)
                      FilledButton(
                        onPressed: () =>
                            NavigationService.go(value.path!, replace: true),
                        child: Text(context.tr('workspaceOpenAssessment')),
                      ),
                    if (value.canFinalizeQuiz) ...[
                      FilledButton.icon(
                        onPressed: busy ? null : () => _finish(value),
                        icon: const Icon(Icons.check_circle_outline),
                        label: Text(context.tr('quizFinishTake')),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (value.canContinueDraft) ...[
                      OutlinedButton.icon(
                        onPressed: busy ? null : () => _continueDraft(value),
                        icon: const Icon(Icons.edit_note),
                        label: Text(context.tr('quizContinueDraft')),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (failure != null)
                      Text(
                        context.tr(failure!),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (busy) const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          NavigationService.go('/v1/studies', replace: true),
                      child: Text(context.tr('workspaceStudiesNav')),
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
