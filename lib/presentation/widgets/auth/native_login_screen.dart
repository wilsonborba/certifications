import 'package:flutter/material.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/presentation/widgets/auth/desktop_sync_auth.dart';

class NativeLoginScreen extends StatefulWidget {
  const NativeLoginScreen({super.key});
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
        setState(
          () => _notice = 'Finish signing in in your browser, then try again.',
        );
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _notice = 'Could not finish sign in. Start again or try again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sign in')),
    body: Center(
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
                'Finish signing in in your browser',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Return here after you approve the sign in. Your session lasts until you close this app.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _finish,
                child: Text(_busy ? 'Checking…' : 'Finish sign in'),
              ),
              if (_notice != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(_notice!),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
