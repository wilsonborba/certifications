import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../core/settings.dart';
import '../models/linux_update.dart';
import 'linux_app_updater_stub.dart'
    if (dart.library.io) 'linux_app_updater_io.dart'
    as platform;

abstract class LinuxUpdateBackend {
  bool get supported;
  Future<LinuxRelease> fetchRelease();
  Future<LinuxBuild?> installedBuild();
  Future<void> install(
    LinuxRelease? release,
    void Function(LinuxUpdateProgress) progress,
  );
}

/// App-global state: opening/closing the avatar never cancels an update.
class LinuxAppUpdater extends ChangeNotifier {
  LinuxAppUpdater(this.backend, {LinuxBuild? running}) : _running = running;
  static final instance = LinuxAppUpdater(platform.createLinuxUpdateBackend());
  final LinuxUpdateBackend backend;
  LinuxBuild? _running;
  LinuxBuild? get running => _running;
  LinuxBuild? installed;
  LinuxRelease? release;
  LinuxUpdateFailure? error;
  LinuxUpdateProgress? progress;
  bool checked = false;
  bool busy = false;
  bool get supported => backend.supported;
  bool get restartRequired =>
      installed != null && _running != null && installed!.newerThan(_running!);
  bool get available =>
      release != null &&
      _running != null &&
      release!.build.newerThan(installed ?? _running!);

  Future<void> initialize() async {
    if (!supported) return;
    try {
      final value = jsonDecode(await rootBundle.loadString('version.json'));
      final build = LinuxBuild.fromJson(value as Map<String, dynamic>);
      // Compiler identity remains immutable even if another process replaces disk.
      if (build.version != Settings.buildName ||
          build.number != Settings.buildNumber) {
        throw const LinuxUpdateFailure('version');
      }
      _running = build;
    } catch (_) {
      error = const LinuxUpdateFailure('version');
    }
  }

  Future<void> check() async {
    if (!supported || busy) return;
    busy = true;
    error = null;
    progress = const LinuxUpdateProgress('checking');
    notifyListeners();
    try {
      if (_running == null) throw const LinuxUpdateFailure('version');
      installed = await backend.installedBuild();
      release = await backend.fetchRelease();
      checked = true;
    } catch (failure) {
      error = failure is LinuxUpdateFailure
          ? failure
          : const LinuxUpdateFailure('network');
    } finally {
      busy = false;
      progress = null;
      notifyListeners();
    }
  }

  Future<void> install() async {
    if (!supported ||
        busy ||
        error != null ||
        (!available && !restartRequired)) {
      return;
    }
    busy = true;
    error = null;
    progress = const LinuxUpdateProgress('locking');
    notifyListeners();
    try {
      await backend.install(restartRequired ? null : release, (value) {
        progress = value;
        notifyListeners();
      });
    } catch (failure) {
      error = failure is LinuxUpdateFailure
          ? failure
          : const LinuxUpdateFailure('install');
    } finally {
      busy = false;
      progress = null;
      notifyListeners();
    }
  }
}
