import 'dart:convert';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/question_authoring_service.dart';
import 'package:certifications/dal/remote/certifications_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test('retention status and visibility never grant quiz editing', () {
    for (final status in ['draft', 'active', 'retained']) {
      final study = Study.fromJson({
        'id': 'study',
        'status': status,
        'quiz_id': 'quiz',
        'visibility': 'private',
      });
      expect(study.canEditQuiz, isFalse);
      expect(study.canFinalizeQuiz, isFalse);
      expect(study.canAdoptDraft, isFalse);
      expect(study.isQuizActive, isFalse);
      expect(study.isQuizDraft, isFalse);
    }
    final draft = Study.fromJson({
      'study': {
        'id': 'study',
        'status': 'active',
        'quiz_lifecycle': 'draft',
        'can_edit': true,
        'can_finalize': true,
        'can_adopt_draft': false,
        'quiz_version_id': 'version',
        'answer_knowledge_known': false,
      },
    });
    expect(draft.isQuizDraft, isTrue);
    expect(draft.canEditQuiz, isTrue);
    expect(draft.quizVersionId, 'version');
    expect(draft.answerKnowledgeKnown, isFalse);
  });
  test(
    'reveal uses explicit POST acknowledgement and exact revision',
    () async {
      final calls = <Object>[];
      final service = QuestionAuthoringService(
        client: CertificationsApiClient(
          request:
              ({
                required method,
                required url,
                headers,
                body,
                queryParams,
              }) async {
                calls.add([method, url.path, body]);
                return http.Response(
                  jsonEncode({
                    'id': 'q',
                    'version_id': 'v',
                    'version_num': 1,
                    'language': 'en',
                    'origin': 'generated_with_cortex',
                    'prompt': 'Question',
                    'alternatives': [
                      {'id': 'a', 'text': 'One'},
                      {'id': 'b', 'text': 'Two'},
                    ],
                    'correct_id': 'a',
                    'explanation': 'Key',
                    'visuals': [],
                  }),
                  200,
                );
              },
        ),
      );
      final q = await service.revealForEdit(
        studyId: 's',
        questionId: 'q',
        expectedVersionId: 'v',
      );
      expect(q.correctId, 'a');
      expect(calls.single, [
        'POST',
        '/apps/certifications/v1/studies/s/questions/q/answer-reveal',
        {'expected_version_id': 'v', 'acknowledge_practice_only': true},
      ]);
      await expectLater(
        service.revealForEdit(
          studyId: 's',
          questionId: 'q',
          expectedVersionId: 'stale',
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'publishing Active changes visibility without sending editable metadata',
    () async {
      final calls = <Object?>[];
      final service = QuestionAuthoringService(
        client: CertificationsApiClient(
          request:
              ({
                required method,
                required url,
                headers,
                body,
                queryParams,
              }) async {
                calls.add(body);
                return http.Response(
                  jsonEncode({
                    'id': 'quiz',
                    'title': 'Frozen title',
                    'question_count': 1,
                  }),
                  200,
                );
              },
        ),
      );
      await service.publishFrozen(
        studyId: 'study',
        expectedQuizVersionId: 'stable-version',
      );
      expect(calls.single, {'expected_quiz_version_id': 'stable-version'});
    },
  );
}
