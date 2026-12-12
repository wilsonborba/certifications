import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/services/study_api_service.dart';

enum PreparedStudyDestinationKind {
  configuration,
  generationProgress,
  assessment,
  resumeAttempt,
  choice,
  authenticationRequired,
  notAccessible,
  unavailable,
}

/// Only routing identifiers from owner-authorized reads. No question payloads.
class PreparedStudyDestination {
  const PreparedStudyDestination(
    this.kind, {
    this.path,
    this.studyId,
    this.quizId,
    this.launchIntent = 'assessment',
    this.canContinueDraft = false,
    this.canAdoptDraft = false,
    this.canFinalizeQuiz = false,
    this.canTake = true,
    this.quizVersionId,
  });
  final PreparedStudyDestinationKind kind;
  final String? path, studyId, quizId;
  final String launchIntent;
  final bool canContinueDraft, canAdoptDraft, canFinalizeQuiz, canTake;
  final String? quizVersionId;
}

/// Opening a saved resource performs GETs only. Starting, editing, resuming a
/// provider job, and creating another generation all remain explicit actions.
class PreparedStudyDestinationResolver {
  PreparedStudyDestinationResolver({
    StudyApiService? studies,
    AttemptReviewApiService? attempts,
    this.readTimeout = const Duration(seconds: 15),
  }) : _studies = studies ?? StudyApiService(),
       _attempts = attempts ?? AttemptReviewApiService();
  final Duration readTimeout;
  final StudyApiService _studies;
  final AttemptReviewApiService _attempts;

  Future<PreparedStudyDestination> resolve(String studyId) async {
    try {
      final study = await _studies.get(studyId).timeout(readTimeout);
      if (study.id != studyId) {
        return const PreparedStudyDestination(
          PreparedStudyDestinationKind.unavailable,
        );
      }
      final job = study.latestGeneration;
      if (job != null && (job.studyId != study.id || job.id.isEmpty)) {
        return const PreparedStudyDestination(
          PreparedStudyDestinationKind.unavailable,
        );
      }
      final progress = job != null && job.status != 'completed'
          ? PreparedStudyDestination(
              PreparedStudyDestinationKind.generationProgress,
              path: '/v1/generations/${Uri.encodeComponent(job.id)}',
            )
          : null;
      final quizId = study.quizId;
      final intent = job?.launchIntent ?? study.launchIntent;
      if (quizId.isEmpty) {
        return progress ??
            PreparedStudyDestination(
              PreparedStudyDestinationKind.configuration,
              studyId: study.id,
              launchIntent: intent == 'authoring' ? 'authoring' : 'assessment',
            );
      }
      if (progress != null && job!.isActive && !study.isQuizActive) {
        return progress;
      }
      final pending = await _attempts
          .listAttempts(
            AttemptHistoryQuery(
              quizId: quizId,
              status: AttemptHistoryStatus.inProgress,
              limit: 1,
            ),
          )
          .timeout(readTimeout);
      if (pending.items.isNotEmpty) {
        final attempt = pending.items.first;
        if (attempt.quizId != quizId || attempt.status != 'in_progress') {
          return const PreparedStudyDestination(
            PreparedStudyDestinationKind.unavailable,
          );
        }
        return PreparedStudyDestination(
          PreparedStudyDestinationKind.resumeAttempt,
          path: '/v1/attempts/${Uri.encodeComponent(attempt.id)}',
        );
      }
      final takePath = '/v1/quizzes/${Uri.encodeComponent(quizId)}?take=true';
      if (study.isQuizActive) {
        return PreparedStudyDestination(
          PreparedStudyDestinationKind.assessment,
          path: takePath,
          quizId: quizId,
        );
      }
      if (progress != null) return progress;

      if (study.isQuizDraft || study.canAdoptDraft) {
        return PreparedStudyDestination(
          PreparedStudyDestinationKind.choice,
          path: takePath,
          studyId: study.id,
          quizId: quizId,
          quizVersionId: study.quizVersionId,
          launchIntent: intent == 'authoring' ? 'authoring' : 'assessment',
          canContinueDraft: study.canEditQuiz || study.canAdoptDraft,
          canAdoptDraft: study.canAdoptDraft,
          canFinalizeQuiz: study.canFinalizeQuiz,
          canTake: false,
        );
      }
      if (intent == 'assessment') {
        return PreparedStudyDestination(
          PreparedStudyDestinationKind.assessment,
          path: takePath,
          quizId: quizId,
        );
      }
      // Study.status is retention state, not affirmative quiz edit permission.
      // Historical/authoring intent cannot make a finalized quiz editable.
      // Missing capabilities remain read-only; old intent cannot grant editing.
      return PreparedStudyDestination(
        PreparedStudyDestinationKind.choice,
        path: takePath,
        studyId: study.id,
        quizId: quizId,
      );
    } on StudyApiException catch (error) {
      return _failure(error.statusCode);
    } on AttemptReviewApiException catch (error) {
      return _failure(error.statusCode);
    } catch (_) {
      return const PreparedStudyDestination(
        PreparedStudyDestinationKind.unavailable,
      );
    }
  }

  PreparedStudyDestination _failure(int status) => PreparedStudyDestination(
    status == 401
        ? PreparedStudyDestinationKind.authenticationRequired
        : status == 403 || status == 404
        ? PreparedStudyDestinationKind.notAccessible
        : PreparedStudyDestinationKind.unavailable,
  );
}
