import 'dart:async';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/domain/services/legal_consent_service.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/core/utils/my_nagivation.dart';

class NativeLoginScreen extends StatefulWidget {
  const NativeLoginScreen({super.key});
  static const route = '/native-login';
  @override
  State<NativeLoginScreen> createState() => _NativeLoginScreenState();
}

class _NativeLoginScreenState extends State<NativeLoginScreen>
    with WidgetsBindingObserver {
  bool _busy = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
    }
  }
  Future<void> _finish() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final ready = await NativeAuthService.instance.finish();
      if (!mounted) return;
      if (ready) {
        unawaited(
          CertificationsLegalConsentService.instance.syncAfterSignIn().catchError(
            (_) => throw StateError('deferred'),
          ).then((_) {}, onError: (_) {}),
        );
        NavigationService.go('/sync', replace: true);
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
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: Text(context.tr('nativeTitle'))),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: AsodyaCard(
            maxWidth: AsodyaSpacing.formMaxWidth,
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AsodyaLogo(AsodyaAppId.certifications, size: 44),
                const SizedBox(height: 16),
                AsodyaIcon(
                  AsodyaIcons.externalLink,
                  size: 28,
                  color: colors.brandPurple,
                ),
                const SizedBox(height: 16),
                Text(
                  context.tr('nativeHeading'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('nativeInstructions'),
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: colors.inkMuted),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceL2,
                    borderRadius: AsodyaRadius.controlBorder,
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    context.trParams('nativeMatchCode', {
                      'code': NativeAuthService.instance.matchCode,
                    }),
                    style: AsodyaTypography.monoStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.inkPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _finish,
                  child: Text(
                    context.tr(_busy ? 'nativeChecking' : 'nativeFinish'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          await NativeAuthService.instance.clear();
                          if (mounted) {
                            NavigationService.go('/', replace: true);
                          }
                        },
                  child: Text(context.tr('nativeRestart')),
                ),
                if (_notice != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      context.tr(_notice!),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.semantic.warning.restInk),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
