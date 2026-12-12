import 'package:certifications/domain/models/quiz_wizard_data.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/quiz_wizard_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'prepared title updates the visible field after its GET completes',
    (tester) async {
      final draft = QuizWizardData();
      Widget app() => MaterialApp(
        home: Scaffold(
          body: Step1ThemeView(wizardData: draft, isDesktop: false),
        ),
      );
      await tester.pumpWidget(app());
      draft.setName('Prepared physics');
      await tester.pumpWidget(app());
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'Prepared physics');
      await tester.enterText(find.byType(TextField), 'My revised topic');
      await tester.pumpWidget(app());
      expect(field.controller!.text, 'My revised topic');
      expect(field.controller!.selection.baseOffset, 'My revised topic'.length);
    },
  );
}
