import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/quiz_wizard_data.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/presentation/widgets/quiz_wizard/desktop_quiz_wizard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget page(
  QuizWizardData draft, {
  Locale locale = const Locale('en'),
  double scale = 1,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackCupertinoLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: Scaffold(
        appBar: AppBar(title: const Text('Certifications')),
        body: Row(
          children: [
            const SizedBox(width: 240),
            Expanded(
              child: Column(
                children: [
                  const SizedBox(height: 60),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: DesktopQuizWizard(
                        wizardData: draft,
                        onPrepareSources: () async => 'fixture',
                        studyApi: StudyApiService(),
                        onGenerate: () {},
                        onInspectSources: () {},
                        isInspectingSources: false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);
QuizWizardData draft(int step, {int sources = 1}) => QuizWizardData()
  ..name = 'Polygon practice'
  ..currentStep = step
  ..setExistingSources(
    List.generate(
      sources,
      (i) => StudySource.fromJson({
        'id': 's$i',
        'filename': 'notes-$i.txt',
        'mime_type': 'text/plain',
        'size_bytes': 128,
        'status': 'ready',
        'selection_kind': 'all',
        'source_kind': 'upload',
      }),
    ),
  );
void main() {
  testWidgets('review count uses singular and plural in EN PT and TH', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final sample in [
      ('en', 'Easy', 'question', 'questions'),
      ('pt', 'Fácil', 'pergunta', 'perguntas'),
      ('th', 'ง่าย', 'คำถาม', 'คำถาม'),
    ]) {
      for (final count in [1, 2]) {
        await tester.pumpWidget(
          page(draft(3)..questionCount = count, locale: Locale(sample.$1)),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            '${sample.$2} • $count ${count == 1 ? sample.$3 : sample.$4}',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    }
  });

  for (final size in [
    const Size(1280, 800),
    const Size(1440, 900),
    const Size(1920, 1080),
  ]) {
    for (var step = 0; step < 4; step++) {
      testWidgets('natural stage $step fits $size with reachable actions', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(page(draft(step)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final scroll = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        expect(
          scroll.maxScrollExtent,
          0,
          reason: 'Ordinary stage should fit its available page height',
        );
        final action = find.text(step == 3 ? 'Generate Quiz Now' : 'Next');
        expect(tester.getBottomRight(action).dy, lessThan(size.height));
      });
    }
  }
  testWidgets('long sources and enlarged text use one vertical page scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(page(draft(1, sources: 30), scale: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final vertical = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .where((s) => s.position.axis == Axis.vertical);
    expect(vertical.length, 1);
    expect(vertical.single.position.maxScrollExtent, greaterThan(0));
    await tester.ensureVisible(find.text('Next'));
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(find.text('Next')).dy, lessThan(800));
  });
}
