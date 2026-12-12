import 'dart:async';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/models/linux_update.dart';
import 'package:certifications/domain/services/linux_app_updater.dart';
import 'package:certifications/presentation/components/workspace/linux_update_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class Backend implements LinuxUpdateBackend {
  @override
  bool supported = true;
  LinuxBuild installed = const LinuxBuild('2.1.3', 8);
  LinuxRelease release = LinuxRelease(
    const LinuxBuild('2.1.4', 9),
    100,
    '0' * 64,
  );
  LinuxUpdateFailure? failure;
  Completer<void>? operation;
  int installs = 0;
  void Function(LinuxUpdateProgress)? report;
  @override
  Future<LinuxBuild?> installedBuild() async => installed;
  @override
  Future<LinuxRelease> fetchRelease() async {
    if (failure != null) throw failure!;
    return release;
  }

  @override
  Future<void> install(
    LinuxRelease? release,
    void Function(LinuxUpdateProgress) progress,
  ) async {
    installs++;
    report = progress;
    await operation?.future;
  }
}

void main() {
  test('version and build must both be monotonic; same is not an update', () {
    const current = LinuxBuild('2.1.3', 8);
    expect(const LinuxBuild('2.1.4', 7).newerThan(current), false);
    expect(const LinuxBuild('2.1.2', 9).newerThan(current), false);
    expect(current.newerThan(current), false);
    expect(const LinuxBuild('2.1.3', 9).newerThan(current), true);
    expect(const LinuxBuild('2.1.4', 9).newerThan(current), true);
  });
  test(
    'metadata rejects caller-selected host/path and invalid size/checksum',
    () {
      final valid = LinuxRelease(
        const LinuxBuild('2.1.4', 9),
        100,
        'a' * 64,
      ).toJson();
      expect(LinuxRelease.fromJson(valid).bytes, 100);
      for (final entry in <String, dynamic>{
        'download_url': 'https://evil.invalid/run.sh',
        'size_bytes': 0,
        'sha256': 'wrong',
        'filename': '../app',
        'version': '${'9' * 500}.1.0',
      }.entries) {
        expect(
          () => LinuxRelease.fromJson({...valid, entry.key: entry.value}),
          throwsA(isA<LinuxUpdateFailure>()),
        );
      }
    },
  );
  test(
    'check is read only; stale running process offers restart; one operation',
    () async {
      final backend = Backend()..installed = const LinuxBuild('2.1.4', 9);
      final updater = LinuxAppUpdater(
        backend,
        running: const LinuxBuild('2.1.3', 8),
      );
      await updater.check();
      expect(updater.restartRequired, true);
      expect(updater.available, false);
      expect(backend.installs, 0);
      backend.operation = Completer();
      final install = updater.install();
      await updater.install();
      expect(backend.installs, 1);
      backend.operation!.complete();
      await install;
    },
  );
  for (final locale in ['en', 'pt', 'th']) {
    testWidgets(
      'dialog $locale narrow/large text has real bytes and retry without mount installation',
      (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final backend = Backend()
          ..failure = const LinuxUpdateFailure('network');
        final updater = LinuxAppUpdater(
          backend,
          running: const LinuxBuild('2.1.3', 8),
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            supportedLocales: [Locale(locale)],
            localizationsDelegates: const [
              AppLocalizationsDelegate(),
              FallbackCupertinoLocalizationsDelegate(),
              FallbackMaterialLocalizationsDelegate(),
              DefaultWidgetsLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: Scaffold(body: LinuxUpdateDialog(updater: updater)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('update-error')), findsOneWidget);
        expect(backend.installs, 0);
        backend.failure = null;
        await updater.check();
        await tester.pumpAndSettle();
        backend.operation = Completer();
        final operation = updater.install();
        await tester.pump();
        backend.report!(
          const LinuxUpdateProgress('downloading', received: 25, total: 100),
        );
        await tester.pump();
        expect(find.text('25 / 100 bytes'), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          .25,
        );
        expect(tester.takeException(), isNull);
        backend.operation!.complete();
        await operation;
        await tester.pumpAndSettle();
      },
    );
  }
  testWidgets('up-to-date has no installation action', (tester) async {
    final backend = Backend()
      ..release = LinuxRelease(const LinuxBuild('2.1.3', 8), 100, '0' * 64);
    final updater = LinuxAppUpdater(
      backend,
      running: const LinuxBuild('2.1.3', 8),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LinuxUpdateDialog(updater: updater)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('This application is up to date.'), findsOneWidget);
    expect(find.text('Install and restart'), findsNothing);
    expect(backend.installs, 0);
  });
}
