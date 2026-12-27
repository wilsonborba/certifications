import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/settings.dart';
import '../../../domain/models/linux_update.dart';
import '../../../domain/services/linux_app_updater.dart';
import '../../../domain/services/macos_app_updater.dart';
import 'linux_update_dialog.dart';

bool get desktopUpdatesSupported =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.macOS => true,
      TargetPlatform.linux => LinuxAppUpdater.instance.supported,
      _ => false,
    };

Future<void> showDesktopUpdateDialog(BuildContext context) {
  if (defaultTargetPlatform != TargetPlatform.macOS) {
    return showLinuxUpdateDialog(context);
  }
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const MacosUpdateDialog(),
  );
}

class MacosUpdateDialog extends StatefulWidget {
  const MacosUpdateDialog({super.key});

  @override
  State<MacosUpdateDialog> createState() => _MacosUpdateDialogState();
}

class _MacosUpdateDialogState extends State<MacosUpdateDialog> {
  Future<AsodyaDesktopRelease?>? _check;
  final _client = http.Client();
  String? _runningVersion;
  bool _installing = false;
  AsodyaDesktopUpdateProgress? _progress;
  String? _installError;

  @override
  void initState() {
    super.initState();
    final raw = Settings.buildName.trim();
    if (RegExp(r'^\d+\.\d+\.\d+$').hasMatch(raw)) {
      _runningVersion = raw;
      _check = const MacosAppUpdater().checkRelease(_client);
    }
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<void> _install(AsodyaDesktopRelease release) async {
    setState(() {
      _installing = true;
      _installError = null;
      _progress = const AsodyaDesktopUpdateProgress(
        AsodyaDesktopUpdateStage.downloading,
      );
    });
    try {
      final outcome = await const MacosAppUpdater().installAndRestart(
        release,
        client: _client,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (mounted &&
          outcome == AsodyaDesktopInstallOutcome.openedVerifiedInstallerFallback) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _installing = false;
          _installError = 'error';
        });
      }
    }
  }

  String _stageText(BuildContext context, AsodyaDesktopUpdateProgress p) {
    final base = linuxUpdateText(context, p.stage.name);
    if (p.stage == AsodyaDesktopUpdateStage.downloading &&
        p.totalBytes != null &&
        p.totalBytes! > 0) {
      final rxMb = (p.receivedBytes / (1024 * 1024)).toStringAsFixed(1);
      final totMb = (p.totalBytes! / (1024 * 1024)).toStringAsFixed(1);
      return '$base $rxMb / $totMb MB';
    }
    return base;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AsodyaDesktopRelease?>(
    future: _check,
    builder: (context, snapshot) {
      String text(String key) => linuxUpdateText(context, key);
      final running = _runningVersion;
      final release = snapshot.data;
      final checking = snapshot.connectionState == ConnectionState.waiting;
      final newer =
          running != null &&
          release != null &&
          compareAsodyaSemver(release.version, running) > 0;
      final error = snapshot.error;
      return PopScope(
        canPop: !_installing,
        child: AlertDialog(
          title: Text(text('title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (running != null) Text('${text('running')}: v$running'),
              if (release != null)
                Text('${text('available')}: v${release.version}'),
              const SizedBox(height: 8),
              if (_installing && _progress != null) ...[
                Text(_stageText(context, _progress!)),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: _progress!.fraction),
              ] else if (_installError != null)
                Text(text(_installError!))
              else
                Text(
                  text(
                    running == null
                        ? 'version'
                        : checking
                        ? 'checking'
                        : error != null
                        ? (error is LinuxUpdateFailure &&
                                  error.code == 'metadata'
                              ? 'metadata'
                              : 'network')
                        : release == null
                        ? 'noMacRelease'
                        : newer
                        ? 'ready'
                        : 'current',
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _installing
                  ? null
                  : () => Navigator.of(context).pop(),
              child: Text(text('close')),
            ),
            if (!_installing && running != null && snapshot.hasError)
              TextButton(
                onPressed: () => setState(
                  () => _check = const MacosAppUpdater().checkRelease(_client),
                ),
                child: Text(text('retry')),
              ),
            if (!_installing && newer)
              FilledButton(
                onPressed: () => _install(release),
                child: Text(text('install')),
              ),
          ],
        ),
      );
    },
  );
}
