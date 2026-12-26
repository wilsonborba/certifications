@TestOn('vm')
library;

// Asodya v3 design system verification: canonical `asodya_ui` color tokens,
// Ubuntu Sans + IBM Plex Sans Thai typography (zero emoji fonts per Rule 30),
// zero StadiumBorder pill rounding, zero BackdropFilter glass blur, and the
// locked Certifications logo with clean `Certifications` title.
import 'dart:io';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/presentation/widgets/design_gallery.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadFonts() async {
  const base = 'lib/presentation/assets/fonts';
  for (final (family, files) in const [
    ('Ubuntu Sans', ['UbuntuSans-Variable.ttf']),
    (
      'IBM Plex Sans Thai',
      [
        'IBMPlexSansThai-Regular.ttf',
        'IBMPlexSansThai-SemiBold.ttf',
        'IBMPlexSansThai-Bold.ttf',
      ],
    ),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File('$base/$f').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  final root = File(Platform.resolvedExecutable).parent.parent.parent.parent
      .parent.parent.path;
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ).readAsBytesSync();
  await (FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(icons))))
      .load();
}

void main() {
  setUpAll(loadFonts);

  for (final (name, theme, active, surface) in [
    (
      'light',
      AppTheme.light(),
      AsodyaColors.brandPurpleLight,
      AsodyaColors.lightSurfaceL1,
    ),
    (
      'dark',
      AppTheme.dark(),
      AsodyaColors.brandPurpleDark,
      AsodyaColors.darkSurfaceL1,
    ),
  ]) {
    test('$name theme uses canonical Asodya v3 tokens and crisp surfaces', () {
      expect(theme.colorScheme.primary, active);
      expect(theme.colorScheme.surface, surface);
      expect(theme.extension<AsodyaThemeExtension>(), isNotNull);
      for (final style in [
        theme.textTheme.bodyLarge!,
        theme.textTheme.displaySmall!,
        theme.textTheme.labelLarge!,
      ]) {
        expect(style.fontFamily, AsodyaTypography.uiFontFamily);
        expect(style.fontFamilyFallback, AsodyaTypography.uiFontFallback);
        expect(style.fontFamilyFallback, isNot(contains('Noto Emoji')));
      }
      // Crisp IBM Carbon + Fluent 2 surfaces: no tint, no Visa StadiumBorder.
      expect(theme.cardTheme.surfaceTintColor, Colors.transparent);
      expect(theme.appBarTheme.surfaceTintColor, Colors.transparent);
      expect(
        theme.filledButtonTheme.style?.shape?.resolve(const {}),
        isNot(isA<StadiumBorder>()),
      );
      expect(
        theme.outlinedButtonTheme.style?.shape?.resolve(const {}),
        isNot(isA<StadiumBorder>()),
      );
      expect(
        theme.elevatedButtonTheme.style?.shape?.resolve(const {}),
        isNot(isA<StadiumBorder>()),
      );
    });
  }

  test('the fonts, licences, and asodya_ui dependency are bundled', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('asodya_ui:'));
    expect(pubspec, contains('family: Ubuntu Sans'));
    expect(pubspec, contains('family: IBM Plex Sans Thai'));
    expect(pubspec, isNot(contains('Noto Emoji')));
    expect(pubspec, isNot(contains('NotoEmoji-OFL.txt')));
    expect(pubspec, isNot(contains('google_fonts')));
    expect(pubspec, isNot(contains('visa_nova_flutter')));
    for (final f in [
      'UbuntuSans-Variable.ttf',
      'UbuntuSans-LICENCE.txt',
      'IBMPlexSansThai-Regular.ttf',
      'IBMPlexSansThai-LICENSE.txt',
    ]) {
      expect(File('lib/presentation/assets/fonts/$f').existsSync(), isTrue);
    }
  });

  final review = Platform.environment['CERTIFICATIONS_REVIEW_DIR'];
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'the gallery shows the locked logo, title and components, ${mode.name}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1280, 2000);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(DesignGallery(initialMode: mode));
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);
        final logo = find.byWidgetPredicate(
          (w) => w is AsodyaLogo && w.app == AsodyaAppId.certifications,
        );
        expect(logo, findsOneWidget);
        expect(find.text('Asodya Certifications'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Certifications'),
          ),
          findsOneWidget,
        );
        for (final type in [
          AsodyaCard,
          AsodyaButton,
          TextField,
          Switch,
          Checkbox,
          AsodyaBadge,
        ]) {
          expect(find.byType(type), findsWidgets);
        }
        expect(find.byType(BackdropFilter), findsNothing);
        if (review != null) {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('$review/design_gallery_${mode.name}.png'),
          );
        }
      },
    );
  }
}
