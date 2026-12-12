@TestOn('vm')
library;

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/app_preferences.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/presentation/components/attachment/app_bar.dart';
import 'package:certifications/presentation/components/boarding/app_bar.dart';
import 'package:certifications/presentation/components/preferences/app_preferences_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'design_system_test.dart' show loadFonts;

Widget headerApp({
  required String locale,
  required double scale,
  required bool attachment,
  double? paneWidth,
  VoidCallback? onLogin,
}) {
  final preferences = AppPreferences()..locale = Locale(locale);
  final copy = AppLocalizations(Locale(locale));
  final page = Scaffold(
    appBar: attachment
        ? AttachmentAppBar(title: copy.text('certificateVerification'))
        : BoardingAppBar(
            logoAsset: 'lib/presentation/assets/img/temp_logo.png',
          ),
    endDrawer: attachment
        ? const AttachmentSideMenu()
        : MobileSideMenu(onLogin: onLogin),
  );
  return MaterialApp(
    theme: AppTheme.light(),
    locale: Locale(locale),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizationsDelegate(),
      FallbackCupertinoLocalizationsDelegate(),
      FallbackMaterialLocalizationsDelegate(),
      DefaultWidgetsLocalizations.delegate,
      DefaultMaterialLocalizations.delegate,
    ],
    builder: (context, child) => AppPreferencesScope(
      preferences: preferences,
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
    home: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: paneWidth, child: page),
    ),
  );
}

void main() {
  setUpAll(loadFonts);
  for (final attachment in [false, true]) {
    final breakpoint = attachment ? 1400.0 : 1024.0;
    for (final locale in ['en', 'pt', 'th']) {
      testWidgets(
        '${attachment ? 'attachment' : 'boarding'} $locale fits widths and text sizes',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          for (final scale in [1.0, 1.5, 2.0]) {
            for (final width in {
              320.0,
              390.0,
              719.0,
              720.0,
              799.0,
              800.0,
              breakpoint * scale - 1,
              breakpoint * scale,
              breakpoint * scale + 1,
              1440.0,
              2880.0,
            }) {
              tester.view.physicalSize = Size(width, 900);
              await tester.pumpWidget(
                headerApp(locale: locale, scale: scale, attachment: attachment),
              );
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason: 'width=$width scale=$scale',
              );
              final compact = width < breakpoint * scale;
              expect(
                find.byIcon(Icons.menu),
                compact ? findsOneWidget : findsNothing,
              );
              if (compact) {
                final title = attachment
                    ? find.text(
                        AppLocalizations(
                          Locale(locale),
                        ).text('certificateVerification'),
                      )
                    : find.byKey(const Key('bar-app-name'));
                if (title.evaluate().isNotEmpty) {
                  expect(
                    tester.getRect(title).right,
                    lessThanOrEqualTo(
                      tester.getRect(find.byIcon(Icons.menu)).left,
                    ),
                  );
                }
              } else {
                expect(find.byType(AppPreferencesButton), findsOneWidget);
                final title = attachment
                    ? find.text(
                        AppLocalizations(
                          Locale(locale),
                        ).text('certificateVerification'),
                      )
                    : find.byKey(const Key('bar-app-name'));
                expect(
                  tester.getRect(title).right,
                  lessThanOrEqualTo(
                    tester.getRect(find.byType(AppPreferencesButton)).left,
                  ),
                );
              }
              if (!attachment) {
                expect(tester.getSize(find.byType(Image)), const Size(50, 50));
              }
            }
          }
        },
      );
    }
  }

  testWidgets('800px pane uses compact navigation inside a wide window', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      headerApp(locale: 'en', scale: 1, attachment: false, paneWidth: 800),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.menu), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'compact drawer retains login and scrollable preferences at enlarged text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 700);
      addTearDown(tester.view.reset);
      var logins = 0;
      await tester.pumpWidget(
        headerApp(
          locale: 'en',
          scale: 2,
          attachment: false,
          onLogin: () => logins++,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.byType(AppPreferencesPanel), findsOneWidget);
      expect(find.text('Plans'), findsOneWidget);
      expect(find.text('About'), findsOneWidget);
      expect(find.text('Sign up'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      await tester.ensureVisible(find.text('Log in'));
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
      expect(logins, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
