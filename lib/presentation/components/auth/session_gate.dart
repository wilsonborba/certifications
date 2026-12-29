import 'dart:async';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/legal_consent_service.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/presentation/components/auth/login_redirect.dart';
import 'package:certifications/presentation/widgets/auth/native_login_screen.dart';
import 'package:certifications/presentation/widgets/onboarding/native_legal_onboarding_screen.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({
    super.key,
    this.preparedStudyId,
    this.authenticatedChild,
    this.launchIntent = 'assessment',
    this.requestedPath,
    this.session,
    this.legalConsentService,
    this.enforceNativeOnboarding = false,
  });

  final String? preparedStudyId;
  final Widget? authenticatedChild;
  final String launchIntent;
  final String? requestedPath;
  final SessionService? session;
  final CertificationsLegalConsentService? legalConsentService;

  /// Enables the native 3-step onboarding legal gate (`AS3.NATIVE.01`).
  /// Defaults to false for isolated widget harnesses; [App] enables it on
  /// supported native platforms automatically.
  final bool enforceNativeOnboarding;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late final session = widget.session ?? SessionService.instance;
  late final _consent =
      widget.legalConsentService ?? CertificationsLegalConsentService.instance;
  late Future<SessionStatus> _check = session.refresh();
  bool _consentReady = false;
  bool _hasLocalConsent = false;
  bool _syncTriggered = false;

  String get destination =>
      widget.requestedPath ??
      (widget.preparedStudyId == null
          ? '/v1/dashboard'
          : '/v1/studies/${Uri.encodeComponent(widget.preparedStudyId!)}');

  bool get _shouldGateNativeOnboarding =>
      widget.enforceNativeOnboarding &&
      CertificationsLegalConsentService.isNativePlatform();

  bool _startingSignIn = false;
  bool _signInFailed = false;

  @override
  void initState() {
    super.initState();
    if (_shouldGateNativeOnboarding) {
      unawaited(_loadConsentState());
    } else {
      _consentReady = true;
      _hasLocalConsent = true;
    }
  }

  Future<void> _loadConsentState() async {
    final accepted = await _consent.hasLocalAcceptance();
    if (!mounted) return;
    setState(() {
      _hasLocalConsent = accepted;
      _consentReady = true;
    });
  }

  void _syncConsentIfAuthenticated() {
    if (!_hasLocalConsent || !_consentReady) {
      _hasLocalConsent = true;
      _consentReady = true;
    }
    if (_syncTriggered || !CertificationsLegalConsentService.isNativePlatform()) {
      return;
    }
    _syncTriggered = true;
    unawaited(() async {
      try {
        final local = _consent.cachedConsent;
        if (local != null && local.needsRemoteSync) {
          await _consent.syncAfterSignIn();
        } else {
          await _consent.markSyncedAccepted();
        }
      } catch (_) {
        // Keep local state intact so a later session retry can sync.
      }
    }());
  }

  Future<void> _startSignIn() async {
    setState(() {
      _startingSignIn = true;
      _signInFailed = false;
    });
    try {
      final url = await urlRedirectionToAuth(returnTo: destination);
      if (!mounted) return;
      if (kIsWeb) {
        redirectToUrl(url);
      } else {
        final opened = await launchUrl(
          Uri.parse(url),
          mode: LaunchMode.externalApplication,
        );
        if (!opened) {
          throw StateError('Browser unavailable');
        }
        if (mounted) {
          NavigationService.go(NativeLoginScreen.route);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _signInFailed = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _startingSignIn = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => FutureBuilder<SessionStatus>(
      future: _check,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (session.status == SessionStatus.authenticated) {
          _syncConsentIfAuthenticated();
          return KeyedSubtree(
            key: ValueKey(session.revision),
            child: WorkspaceSessionScope(
              session: session,
              child:
                  widget.authenticatedChild ??
                  CanonicalEntry(path: destination),
            ),
          );
        }
        if (session.status == SessionStatus.anonymous &&
            !kIsWeb &&
            NativeAuthService.instance.pending &&
            !_signInFailed) {
          return const NativeLoginScreen();
        }
        if (_shouldGateNativeOnboarding &&
            session.status == SessionStatus.anonymous &&
            !_consentReady) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (_shouldGateNativeOnboarding &&
            session.status == SessionStatus.anonymous &&
            !_hasLocalConsent) {
          return NativeLegalOnboardingScreen(
            service: _consent,
            onAccepted: () {
              if (mounted) {
                setState(() => _hasLocalConsent = true);
              }
            },
          );
        }
        final unavailable = session.status != SessionStatus.anonymous;
        final ext = AsodyaThemeExtension.of(context);
        final colors = ext.colors;

        return Scaffold(
          backgroundColor: colors.canvas,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: AsodyaCard(
                  accentEdge: unavailable ? AsodyaAccentEdge.left : null,
                  accentColor: unavailable
                      ? colors.semantic.warning.accent
                      : null,
                  maxWidth: AsodyaSpacing.formMaxWidth,
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AsodyaLogo(AsodyaAppId.certifications, size: 52),
                      const SizedBox(height: 16),
                      Text(
                        context.tr('appName'),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.tr(
                          unavailable
                              ? 'workspaceUnavailableBody'
                              : 'sessionSignInPrompt',
                        ),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: unavailable
                            ? () {
                                final next = session.refresh();
                                setState(() {
                                  _check = next;
                                });
                              }
                            : _startingSignIn
                            ? null
                            : _startSignIn,
                        child: Text(
                          context.tr(
                            unavailable
                                ? 'retry'
                                : _startingSignIn
                                ? 'nativeChecking'
                                : 'logIn',
                          ),
                        ),
                      ),
                      if (_signInFailed)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Text(
                            context.tr('nativeStartFailed'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colors.semantic.danger.accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Compatibility adapters enter the named router instead of constructing a
/// second screen behind a stale browser URL.
class CanonicalEntry extends StatefulWidget {
  const CanonicalEntry({required this.path, super.key});
  final String path;
  @override
  State<CanonicalEntry> createState() => _CanonicalEntryState();
}

class _CanonicalEntryState extends State<CanonicalEntry> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) NavigationService.go(widget.path, replace: true);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
