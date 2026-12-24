import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';
import 'package:certifications/presentation/components/workspace/desktop_update_action.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('compact workspace offers the action on desktop only', (
    tester,
  ) async {
    const button = ValueKey('desktop-app-update');
    try {
      for (final platform in [
        TargetPlatform.linux,
        TargetPlatform.macOS,
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.windows,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(platform),
            localizationsDelegates: const [AppLocalizationsDelegate()],
            home: const Scaffold(
              appBar: WorkspaceAppBar(expandedActions: false, showMenu: false),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(WorkspaceAppBar),
          findsOneWidget,
          reason: platform.name,
        );
        final desktop =
            platform == TargetPlatform.macOS ||
            (platform == TargetPlatform.linux && desktopUpdatesSupported);
        expect(
          find.byKey(button),
          desktop ? findsOneWidget : findsNothing,
          reason: platform.name,
        );
        if (platform == TargetPlatform.macOS) {
          await tester.tap(find.byKey(button));
          await tester.pumpAndSettle();
          expect(find.byType(MacosUpdateDialog), findsOneWidget);
        }
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
