import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/models/attempt_review.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/domain/services/attempt_review_api_service.dart';
import 'package:certifications/domain/services/prepared_study_destination.dart';

class Studies extends StudyApiService {
  Studies(this.data);
  final Map<String, dynamic> data;
  int? failure;
  int reads = 0;
  @override
  Future<Study> get(String id) async {
    reads++;
    if (failure != null) throw StudyApiException(failure!);
    return Study.fromJson({'study': data, 'sources': []});
  }
}

class Attempts extends AttemptReviewApiService {
  final queries = <AttemptHistoryQuery>[];
  int? failure;
  bool active = false;
  @override
  Future<AttemptHistoryPage> listAttempts(AttemptHistoryQuery query) async {
    queries.add(query);
    if (failure != null) throw AttemptReviewApiException(failure!);
    return AttemptHistoryPage.fromJson({
      'items': active
          ? [
              {
                'id': 'attempt-1',
                'quiz_id': 'quiz-1',
                'quiz_title': 'Fixture',
                'quiz_origin': 'generated',
                'quiz_version_id': 'version-1',
                'status': 'in_progress',
                'started_at': 1,
              },
            ]
          : [],
      'total': active ? 1 : 0,
      'limit': 1,
      'offset': 0,
    });
  }
}

Map<String, dynamic> job(String status, {String? intent}) => {
  'id': 'job-1',
  'study_id': 'study-1',
  'status': status,
  'language': 'en',
  'requested_count': 1,
  'queue_position': 0,
  'saved_count': status == 'completed' ? 1 : 0,
  'stop_requested': false,
  'error_code': '',
  'queued_at': 1,
  'launch_intent': intent,
};

class WaitingStudy extends StudyApiService {
  @override
  Future<Study> get(String id) => Completer<Study>().future;
}

void main() {
  test(
    'active quiz and existing attempt outrank terminal generation history on prepared links',
    () async {
      for (final status in ['failed', 'cancelled']) {
        for (final pending in [false, true]) {
          final studies = Studies({
            'id': 'study-1',
            'quiz_id': 'quiz-1',
            'quiz_lifecycle': 'active',
            'latest_generation': job(status),
          });
          final attempts = Attempts()..active = pending;
          final value = await PreparedStudyDestinationResolver(
            studies: studies,
            attempts: attempts,
          ).resolve('study-1');
          expect(
            value.kind,
            pending
                ? PreparedStudyDestinationKind.resumeAttempt
                : PreparedStudyDestinationKind.assessment,
          );
          expect(
            value.path,
            pending ? '/v1/attempts/attempt-1' : '/v1/quizzes/quiz-1?take=true',
          );
          expect(studies.data['latest_generation'], job(status));
        }
      }
    },
  );

  test(
    'server draft capabilities produce explicit choices without starting or revealing',
    () async {
      for (final sample in [
        {
          'quiz_lifecycle': 'draft',
          'can_edit': true,
          'can_finalize': true,
          'can_adopt_draft': false,
        },
        {
          'quiz_lifecycle': 'legacy_unclassified',
          'can_edit': false,
          'can_finalize': false,
          'can_adopt_draft': true,
        },
      ]) {
        final studies = Studies({
          'id': 'study-1',
          'quiz_id': 'quiz-1',
          'quiz_version_id': 'v1',
          'launch_intent': 'assessment',
          ...sample,
        });
        final attempts = Attempts();
        final destination = await PreparedStudyDestinationResolver(
          studies: studies,
          attempts: attempts,
        ).resolve('study-1');
        expect(destination.kind, PreparedStudyDestinationKind.choice);
        expect(destination.canTake, isFalse);
        expect(destination.canContinueDraft, isTrue);
        expect(destination.canFinalizeQuiz, sample['can_finalize']);
        expect(destination.canAdoptDraft, sample['can_adopt_draft']);
        expect(destination.quizVersionId, 'v1');
        expect(studies.reads, 1);
      }
    },
  );

  late Studies studies;
  late Attempts attempts;
  late PreparedStudyDestinationResolver resolver;
  setUp(() {
    studies = Studies({'id': 'study-1', 'title': 'Fixture', 'status': 'draft'});
    attempts = Attempts();
    resolver = PreparedStudyDestinationResolver(
      studies: studies,
      attempts: attempts,
    );
  });
  test(
    'read deadlines become unavailable rather than indefinite loading',
    () async {
      final resolver = PreparedStudyDestinationResolver(
        studies: WaitingStudy(),
        readTimeout: const Duration(milliseconds: 5),
      );
      expect(
        (await resolver.resolve('study-1')).kind,
        PreparedStudyDestinationKind.unavailable,
      );
    },
  );
  test(
    'actual HTTP envelopes resolve through GET-only owner endpoints',
    () async {
      final requests = <String>[];
      final adapter = ApiAdapter(
        client: MockClient((request) async {
          requests.add('${request.method} ${request.url.path}');
          expect(request.method, 'GET');
          if (request.url.path.endsWith('/studies/study-1')) {
            return http.Response(
              jsonEncode({
                'study': {
                  'id': 'study-1',
                  'quiz_id': 'quiz-1',
                  'launch_intent': 'assessment',
                },
                'sources': [],
              }),
              200,
            );
          }
          expect(request.url.path.endsWith('/attempts'), isTrue);
          expect(request.url.queryParameters['status'], 'in_progress');
          expect(request.url.queryParameters['quiz_id'], 'quiz-1');
          return http.Response(
            jsonEncode({'items': [], 'total': 0, 'limit': 1, 'offset': 0}),
            200,
          );
        }),
      );
      final resolver = PreparedStudyDestinationResolver(
        studies: StudyApiService(adapter: adapter),
        attempts: AttemptReviewApiService(adapter: adapter),
      );
      expect(
        (await resolver.resolve('study-1')).path,
        '/v1/quizzes/quiz-1?take=true',
      );
      expect(requests.length, 2);
      expect(requests.any((path) => path.contains('/questions')), isFalse);
    },
  );
  test(
    'fresh owned prepared configuration does not generate or read questions',
    () async {
      final result = await resolver.resolve('study-1');
      expect(result.kind, PreparedStudyDestinationKind.configuration);
      expect(result.studyId, 'study-1');
      expect(studies.reads, 1);
      expect(attempts.queries, isEmpty);
    },
  );
  for (final status in ['queued', 'running', 'failed', 'cancelled']) {
    test(
      '$status generation opens only the existing progress resource',
      () async {
        studies.data['latest_generation'] = job(status);
        final result = await resolver.resolve('study-1');
        expect(result.path, '/v1/generations/job-1');
        expect(result.kind, PreparedStudyDestinationKind.generationProgress);
        expect(attempts.queries, isEmpty);
      },
    );
  }
  test(
    'assessment opens explicit consent and filters owner pending attempts',
    () async {
      studies.data.addAll({
        'quiz_id': 'quiz-1',
        'launch_intent': 'assessment',
        'latest_generation': job('completed', intent: 'assessment'),
      });
      final result = await resolver.resolve('study-1');
      expect(result.path, '/v1/quizzes/quiz-1?take=true');
      expect(result.kind, PreparedStudyDestinationKind.assessment);
      final query = attempts.queries.single;
      expect(query.quizId, 'quiz-1');
      expect(query.status, AttemptHistoryStatus.inProgress);
      expect(query.limit, 1);
    },
  );
  test(
    'existing own attempt resumes its running view before any new start',
    () async {
      studies.data['quiz_id'] = 'quiz-1';
      attempts.active = true;
      final result = await resolver.resolve('study-1');
      expect(result.kind, PreparedStudyDestinationKind.resumeAttempt);
      expect(result.path, '/v1/attempts/attempt-1');
    },
  );
  for (final intent in [null, 'authoring', 'unknown']) {
    test(
      '$intent quiz never automatically enters an author answer list',
      () async {
        studies.data.addAll({'quiz_id': 'quiz-1', 'launch_intent': intent});
        final result = await resolver.resolve('study-1');
        expect(result.kind, PreparedStudyDestinationKind.choice);
        expect(result.path, '/v1/quizzes/quiz-1?take=true');
        expect(result.path, isNot(contains('/questions')));
      },
    );
  }
  for (final status in [401, 403, 404, 503]) {
    test('owner study $status fails closed', () async {
      studies.failure = status;
      final result = await resolver.resolve('study-1');
      expect(
        result.kind,
        status == 401
            ? PreparedStudyDestinationKind.authenticationRequired
            : status == 503
            ? PreparedStudyDestinationKind.unavailable
            : PreparedStudyDestinationKind.notAccessible,
      );
      expect(result.path, isNull);
      expect(attempts.queries, isEmpty);
    });
  }
  test('attempt lookup failure never falls back to a new attempt', () async {
    studies.data['quiz_id'] = 'quiz-1';
    attempts.failure = 503;
    final result = await resolver.resolve('study-1');
    expect(result.kind, PreparedStudyDestinationKind.unavailable);
    expect(result.path, isNull);
  });
  test('mismatched returned study or generation fails closed', () async {
    studies.data['id'] = 'other';
    expect(
      (await resolver.resolve('study-1')).kind,
      PreparedStudyDestinationKind.unavailable,
    );
    studies.data['id'] = 'study-1';
    studies.data['latest_generation'] = {
      ...job('running'),
      'study_id': 'other',
    };
    expect(
      (await resolver.resolve('study-1')).kind,
      PreparedStudyDestinationKind.unavailable,
    );
  });
}
