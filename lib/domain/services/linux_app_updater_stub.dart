import 'linux_app_updater.dart';
import '../models/linux_update.dart';

LinuxUpdateBackend createLinuxUpdateBackend() => _Unsupported();

class _Unsupported implements LinuxUpdateBackend {
  @override
  bool get supported => false;
  @override
  Future<LinuxRelease> fetchRelease() => throw UnsupportedError('Linux only');
  @override
  Future<LinuxBuild?> installedBuild() async => null;
  @override
  Future<void> install(
    LinuxRelease? release,
    void Function(LinuxUpdateProgress) progress,
  ) => throw UnsupportedError('Linux only');
}
