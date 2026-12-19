import 'package:flutter_test/flutter_test.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';

void main() {
  test(
    'nested canonical and handoff routes keep the correct parent section',
    () {
      const groups = {
        '/v1/dashboard': ['/v1/dashboard'],
        '/v1/studies': [
          '/v1/studies',
          '/v1/studies/new?intent=authoring',
          '/v1/studies/study-1',
          '/studies/study-1',
          '/v1/studies/study-1/questions',
          '/v1/generations/job-1',
          '/v1/studies/quizzes/quiz-1/statistics',
        ],
        '/v1/history': [
          '/v1/history?status=in_progress',
          '/v1/attempts/attempt-1',
          '/v1/attempts/attempt-1/results',
        ],
        '/v1/catalog': [
          '/v1/catalog?q=science',
          '/v1/quizzes/quiz-1',
          '/v1/quizzes/quiz-1?take=true',
          '/v1/quizzes/quiz-1/statistics',
        ],
        '/v1/certificates': [
          '/v1/certificates',
          '/v1/certificates/CODE-1',
          '/certificates/CODE-1',
        ],
      };
      for (final group in groups.entries) {
        for (final path in group.value) {
          expect(
            AuthenticatedShell.selectedSection(path),
            group.key,
            reason: path,
          );
        }
      }
      expect(AuthenticatedShell.selectedSection('/plans'), isNull);
      expect(AuthenticatedShell.selectedSection('/unknown'), isNull);
    },
  );
}
