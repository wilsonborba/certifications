import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/study_questions_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _UnavailableStudyService extends StudyApiService {
  int reads = 0;

  @override
  Future<Study> get(String id) async {
    reads++;
    expect(id, 'prepared-review');
    throw StateError('fixture unavailable');
  }
}

void main() {
  testWidgets('question entry retries its authoritative study read', (
    tester,
  ) async {
    final service = _UnavailableStudyService();
    await tester.pumpWidget(
      MaterialApp(
        home: StudyQuestionsEntry(studyId: 'prepared-review', service: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.reads, 1);
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(service.reads, 2);
    expect(tester.takeException(), isNull);
  });
}
