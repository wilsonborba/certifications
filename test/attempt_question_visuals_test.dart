import 'dart:async';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/attempt_visual.dart';
import 'package:certifications/domain/services/attempt_visual_service.dart';
import 'package:certifications/presentation/components/quiz/attempt_question_visuals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'fixtures/attempt_reference_png.dart';

const first = AttemptVisualReference(
  id: 'visual-1',
  mimeType: 'image/png',
  createdAt: 1,
);
const second = AttemptVisualReference(
  id: 'visual-2',
  mimeType: 'image/png',
  createdAt: 2,
);

class Images extends AttemptVisualService {
  final calls = <String>[];
  final cancels = <Future<void>>[];
  final pending = <String, Completer<AttemptVisualData>>{};
  Object? error;
  @override
  Future<AttemptVisualData> load({
    required String attemptId,
    required String questionVersionId,
    required AttemptVisualReference visual,
    Future<void>? cancel,
  }) async {
    calls.add('$attemptId/$questionVersionId/${visual.id}');
    if (cancel != null) cancels.add(cancel);
    if (error != null) throw error!;
    return pending[questionVersionId]?.future ??
        AttemptVisualData(bytes: referencePng(), width: 2, height: 2);
  }
}

Widget host(
  Images images, {
  String version = 'pinned-v',
  List<AttemptVisualReference> refs = const [first, second],
  Locale locale = const Locale('en'),
  bool dark = false,
}) => MaterialApp(
  locale: locale,
  theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizationsDelegate(),
    FallbackCupertinoLocalizationsDelegate(),
    FallbackMaterialLocalizationsDelegate(),
    DefaultWidgetsLocalizations.delegate,
    DefaultMaterialLocalizations.delegate,
  ],
  home: Scaffold(
    body: ListView(
      children: [
        AttemptQuestionVisuals(
          attemptId: 'attempt',
          questionVersionId: version,
          visuals: refs,
          service: images,
          returnPath: '/v1/attempts/attempt',
        ),
      ],
    ),
  ),
);
void main() {
  testWidgets(
    'loads one pinned visual at a time and supports accessible enlargement',
    (t) async {
      final images = Images();
      await t.pumpWidget(host(images));
      await t.pumpAndSettle();
      expect(images.calls, ['attempt/pinned-v/visual-1']);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Reference image 1 of 2'), findsOneWidget);
      final semantics = t.ensureSemantics();
      expect(find.bySemanticsLabel('Reference image 1 of 2'), findsWidgets);
      await t.tap(find.byTooltip('Next reference image'));
      await t.pumpAndSettle();
      expect(images.calls.last, 'attempt/pinned-v/visual-2');
      expect(find.text('Reference image 2 of 2'), findsOneWidget);
      await t.ensureVisible(find.text('Enlarge reference image'));
      await t.pumpAndSettle();
      await t.tap(find.text('Enlarge reference image'));
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);
      semantics.dispose();
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'loading and retry stay explicit, and stale question reads are cancelled',
    (t) async {
      final images = Images()
        ..pending['old'] = Completer()
        ..pending['new'] = Completer();
      await t.pumpWidget(host(images, version: 'old'));
      await t.pump();
      expect(find.text('Loading reference image'), findsOneWidget);
      var cancelled = false;
      images.cancels.first.then((_) => cancelled = true);
      await t.pumpWidget(host(images, version: 'new'));
      await t.pump();
      expect(cancelled, isTrue);
      images.pending['new']!.completeError(const AttemptVisualException(503));
      await t.pumpAndSettle();
      expect(
        find.text('This reference image is unavailable. Retry to load it.'),
        findsOneWidget,
      );
      images.pending.remove('new');
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      images.pending['old']!.complete(
        AttemptVisualData(bytes: referencePng(), width: 2, height: 2),
      );
      await t.pumpAndSettle();
      expect(images.calls.last, 'attempt/new/visual-1');
      expect(find.byType(Image), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'reference viewer fits phone tablet Linux/browser widths and themes',
    (t) async {
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.view.devicePixelRatio = 1;
      for (final width in [320.0, 390.0, 800.0, 1440.0]) {
        for (final lang in ['en', 'pt', 'th']) {
          for (final dark in [false, true]) {
            t.view.physicalSize = Size(width, 900);
            await t.pumpWidget(
              host(Images(), locale: Locale(lang), dark: dark),
            );
            await t.pumpAndSettle();
            expect(find.byType(Image), findsOneWidget);
            expect(t.takeException(), isNull, reason: '$width $lang $dark');
            await t.pumpWidget(const SizedBox());
          }
        }
      }
    },
  );
}
