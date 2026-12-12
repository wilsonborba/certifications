import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/presentation/widgets/auth/desktop_sync_auth.dart';

class NativeLoginScreen extends StatefulWidget {
  const NativeLoginScreen({super.key});
  static const route = '/native-login';
  @override
  State<NativeLoginScreen> createState() => _NativeLoginScreenState();
}

class _NativeLoginScreenState extends State<NativeLoginScreen> {
  bool _busy = false;
  String? _notice;
  Future<void> _finish() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final ready = await NativeAuthService.instance.finish();
      if (!mounted) return;
      if (ready) {
        NavigationService.pushReplacement(const DesktopSyncAuth());
      } else {
        setState(() => _notice = 'nativeNotFinished');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'nativeFailed');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('nativeTitle'))),
    body: Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.open_in_browser, size: 48),
                const SizedBox(height: 20),
                Text(
                  context.tr('nativeHeading'),
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('nativeInstructions'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Text(
                  context.trParams('nativeMatchCode', {
                    'code': NativeAuthService.instance.matchCode,
                  }),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : _finish,
                  child: Text(
                    context.tr(_busy ? 'nativeChecking' : 'nativeFinish'),
                  ),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          await NativeAuthService.instance.clear();
                          if (mounted) {
                            NavigationService.pushReplacement(
                              const DesktopSyncAuth(),
                            );
                          }
                        },
                  child: Text(context.tr('nativeRestart')),
                ),
                if (_notice != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(context.tr(_notice!)),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
