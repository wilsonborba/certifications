import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/presentation/components/auth/login_redirect.dart';
import 'package:certifications/presentation/widgets/auth/native_login_screen.dart';
import 'package:certifications/presentation/components/workspace/authenticated_shell.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({
    super.key,
    this.preparedStudyId,
    this.authenticatedChild,
    this.launchIntent = 'assessment',
    this.requestedPath,
    this.session,
  });
  final String? preparedStudyId;
  final Widget? authenticatedChild;
  final String launchIntent;
  final String? requestedPath;
  final SessionService? session;
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late final session = widget.session ?? SessionService.instance;
  late Future<SessionStatus> _check = session.refresh();
  String get destination =>
      widget.requestedPath ??
      (widget.preparedStudyId == null
          ? '/v1/dashboard'
          : '/v1/studies/${Uri.encodeComponent(widget.preparedStudyId!)}');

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
            NativeAuthService.instance.pending) {
          return const NativeLoginScreen();
        }
        final unavailable = session.status != SessionStatus.anonymous;
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'lib/presentation/assets/img/temp_logo.png',
                        width: 56,
                        height: 56,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        context.tr('appName'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        context.tr(
                          unavailable
                              ? 'workspaceUnavailableBody'
                              : 'sessionSignInPrompt',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: unavailable
                            ? () {
                                final next = session.refresh();
                                setState(() {
                                  _check = next;
                                });
                              }
                            : () async => redirectToUrl(
                                await urlRedirectionToAuth(
                                  returnTo: destination,
                                ),
                              ),
                        child: Text(
                          context.tr(unavailable ? 'retry' : 'logIn'),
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
