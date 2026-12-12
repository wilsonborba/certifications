import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/quiz_wizard_data.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/desktop_quiz_wizard.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/mobile_quiz_wizard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    for (final size in [const Size(390, 844), const Size(820, 1000)]) {
      testWidgets(
        'all stages remain readable/reachable $locale $size at 200% text',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          for (var step = 0; step < 4; step++) {
            final data = QuizWizardData()
              ..name =
                  'A deliberately long harmless fixture topic for layout verification'
              ..currentStep = step;
            data.setExistingSources(
              List.generate(
                8,
                (i) => StudySource.fromJson({
                  'id': 's$i',
                  'filename': 'a-long-dummy-source-filename-$i.txt',
                  'mime_type': 'text/plain',
                  'size_bytes': 128,
                  'status': 'ready',
                  'selection_kind': 'all',
                  'source_kind': 'upload',
                }),
              ),
            );
            final api = StudyApiService();
            final child = size.width < 768
                ? MobileQuizWizard(
                    wizardData: data,
                    onPrepareSources: () async => 'fixture',
                    studyApi: api,
                    onGenerate: () {},
                    onInspectSources: () {},
                    isInspectingSources: false,
                  )
                : DesktopQuizWizard(
                    wizardData: data,
                    onPrepareSources: () async => 'fixture',
                    studyApi: api,
                    onGenerate: () {},
                    onInspectSources: () {},
                    isInspectingSources: false,
                  );
            await tester.pumpWidget(
              MaterialApp(
                key: ValueKey(step),
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizationsDelegate(),
                  FallbackCupertinoLocalizationsDelegate(),
                  FallbackMaterialLocalizationsDelegate(),
                  DefaultWidgetsLocalizations.delegate,
                  DefaultMaterialLocalizations.delegate,
                ],
                home: Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: const TextScaler.linear(2)),
                    child: Scaffold(
                      appBar: AppBar(title: const Text('Certifications')),
                      body: Padding(
                        padding: const EdgeInsets.all(16),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'stage $step');
            final vertical = tester
                .stateList<ScrollableState>(find.byType(Scrollable))
                .where((s) => s.position.axis == Axis.vertical);
            expect(
              vertical.length,
              1,
              reason: 'Exactly one natural vertical page surface',
            );
            final action = find.text(
              AppLocalizations(
                locale,
              ).text(step == 3 ? 'generateQuizNow' : 'next'),
            );
            await tester.ensureVisible(action);
            await tester.pumpAndSettle();
            expect(
              tester.getBottomRight(action).dy,
              lessThanOrEqualTo(size.height),
            );
            expect(
              tester.takeException(),
              isNull,
              reason: 'stage $step after scrolling',
            );
          }
        },
      );
    }
  }
}
