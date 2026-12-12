import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/manual_authoring_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ManualStudyApi extends StudyApiService {
  final titles = <String>[];
  @override
  Future<Study> create(String name) async {
    titles.add(name);
    return Study.fromJson({
      'id': 'manual-study',
      'title': name,
      'status': 'draft',
      'quiz_id': '',
    });
  }
}

void main() {
  testWidgets(
    'manual author opens an empty editor only after title submission, without a source or generation',
    (tester) async {
      final api = _ManualStudyApi();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizationsDelegate(),
            FallbackMaterialLocalizationsDelegate(),
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {
            '/v1/studies/manual-study/questions': (_) =>
                const Scaffold(body: Text('Empty author editor fixture')),
          },
          home: ManualAuthoringEntry(service: api),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.titles, isEmpty);
      await tester.enterText(find.byType(TextField), 'Disposable manual quiz');
      await tester.tap(find.byKey(const Key('manual-authoring-create')));
      await tester.pumpAndSettle();
      expect(api.titles, ['Disposable manual quiz']);
      expect(find.text('Empty author editor fixture'), findsOneWidget);
    },
  );
}
