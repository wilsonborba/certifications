import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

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
    builder: (_) => const MacosUpdateDialog(),
  );
}

class MacosUpdateDialog extends StatefulWidget {
  const MacosUpdateDialog({super.key});

  @override
  State<MacosUpdateDialog> createState() => _MacosUpdateDialogState();
}

class _MacosUpdateDialogState extends State<MacosUpdateDialog> {
  Future<LinuxBuild?>? _check;
  final _client = http.Client();
  LinuxBuild? _running;

  @override
  void initState() {
    super.initState();
    try {
      _running = LinuxBuild.fromJson({
        'version': Settings.buildName,
        'build_number': Settings.buildNumber,
      });
    } on LinuxUpdateFailure {
      // A build with no production identity cannot be compared.
    }
    if (_running != null) _check = const MacosAppUpdater().check(_client);
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<void> _download() async {
    var opened = false;
    try {
      opened = await launchUrl(
        MacosAppUpdater.downloadUri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // The system may not have an external handler.
    }
    if (mounted && !opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(linuxUpdateText(context, 'downloadFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<LinuxBuild?>(
    future: _check,
    builder: (context, snapshot) {
      String text(String key) => linuxUpdateText(context, key);
      final running = _running;
      final release = snapshot.data;
      final checking = snapshot.connectionState == ConnectionState.waiting;
      final newer = running != null && release?.newerThan(running) == true;
      final error = snapshot.error;
      return AlertDialog(
        title: Text(text('title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (running != null) Text('${text('running')}: ${running.label}'),
            if (release != null) Text('${text('available')}: ${release.label}'),
            Text(
              text(
                running == null
                    ? 'version'
                    : checking
                    ? 'checking'
                    : error != null
                    ? (error is LinuxUpdateFailure && error.code == 'metadata'
                          ? 'metadata'
                          : 'network')
                    : release == null
                    ? 'noMacRelease'
                    : newer
                    ? 'manualMacInstall'
                    : 'current',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(text('close')),
          ),
          if (running != null && snapshot.hasError)
            TextButton(
              onPressed: () => setState(
                () => _check = const MacosAppUpdater().check(_client),
              ),
              child: Text(text('retry')),
            ),
          if (newer)
            FilledButton(
              onPressed: _download,
              child: Text(text('downloadMac')),
            ),
        ],
      );
    },
  );
}
