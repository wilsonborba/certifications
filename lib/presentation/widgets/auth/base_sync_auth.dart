import 'dart:async';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_logs.dart';
import 'package:certifications/core/utils/my_nagivation.dart';
import 'package:certifications/domain/services/api_asodya_manager.dart';
import 'package:certifications/domain/services/legal_consent_service.dart';
import 'package:certifications/domain/services/pending_intent_store.dart';
import 'package:certifications/presentation/components/auth/login_redirect.dart';
import 'package:certifications/presentation/components/auth/verify_session.dart';
import 'package:certifications/presentation/components/quiz/futuristic_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:certifications/core/utils/location_adapter.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// a StatefulWidget holding shared logic for Mobile/Desktop
abstract class BaseSyncAuth extends StatefulWidget {
  final String? authExchangeToken;

  const BaseSyncAuth({super.key, this.authExchangeToken});
}

abstract class BaseSyncAuthState<T extends BaseSyncAuth> extends State<T> {
  bool _navigated = false;
  String _landingPath = '/';

  @override
  void initState() {
    super.initState();
    _exchangeTokenAndRoute();
  }

  Future<void> _exchangeTokenAndRoute() async {
    final authExchangeToken = widget.authExchangeToken;

    if (authExchangeToken == null || authExchangeToken.isEmpty) {
      debug('No auth exchange token provided, checking existing session...');
      try {
        final hasSession = await isThereSession(cookieName: 'csrf');

        if (hasSession) {
          if (!kIsWeb) {
            unawaited(
              CertificationsLegalConsentService.instance.syncAfterSignIn().then(
                (_) {},
                onError: (_) {},
              ),
            );
          }
          // pushReplacement (not push): this screen must not linger as a
          // stale route[0] under the landing screen because popUntil((r) =>
          // r.isFirst) elsewhere in the app (quiz cancel, quiz done) relies
          // on the landing screen actually being the first route.
          NavigationService.go(await _landingPathAfterAuth(), replace: true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            cleanUrlAfterNav(path: _landingPath);
          });
        } else {
          _toLogin();
        }
      } catch (e) {
        debug('Error checking session: $e');
        _toLogin();
      }

      return;
    }

    try {
      final resp = await ApiAsodyaManager().exchangeAuthExchangeToken(
        authExchangeToken,
      );

      if (!mounted) return;

      if (resp.statusCode == 200) {
        debug('Token exchange successful.');
        if (!kIsWeb) {
          unawaited(
            CertificationsLegalConsentService.instance.syncAfterSignIn().then(
              (_) {},
              onError: (_) {},
            ),
          );
        }

        _navOnce(() async {
          // If you use MaterialApp.router, this avoids URL updates during the push:
          // Router.neglect(context, () {
          //   NavigationService.pushReplacement(const OnAttachmentScreen());
          // });
          NavigationService.go(await _landingPathAfterAuth(), replace: true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            cleanUrlAfterNav(path: _landingPath);
          });
        });
      } else {
        debug(
          'Auth exchange token exchange failed with status ${resp.statusCode}. Redirecting to login.',
        );
        _toLogin();
      }
    } catch (e) {
      if (!mounted) return;
      debug('Error during auth exchange token exchange: $e');
      _toLogin();
    }
  }

  /// The screen to land on right after authentication succeeds. If the
  /// visitor was redirected here mid-way through taking a shared quiz
  /// (#40), resumes exactly that instead of the generic logged-in home.
  Future<String> _landingPathAfterAuth() async {
    final requested = await PendingIntentStore.instance.consumeReturnPath();
    final prepared = await PendingIntentStore.instance
        .consumePreparedStudyIntent();
    final intent = await PendingIntentStore.instance.consumeQuizIntent();
    _landingPath =
        requested ??
        (prepared != null
            ? '/v1/studies/${Uri.encodeComponent(prepared)}'
            : intent?.quizId != null
            ? '/v1/quizzes/${Uri.encodeComponent(intent!.quizId!)}?take=true'
            : intent?.shareToken != null
            ? '/quizzes/shared/${Uri.encodeComponent(intent!.shareToken!)}'
            : '/v1/dashboard');
    return _landingPath;
  }

  void _toLogin() async {
    _navOnce(() async {
      // External redirect (web-safe)
      redirectToUrl(
        await urlRedirectionToAuth(),
        replace: true,
        removeSlash: true,
      );
    });
  }

  // Ensure we navigate only once & never during build
  void _navOnce(VoidCallback cb) {
    if (_navigated) return;
    _navigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      cb();
    });
  }

  void cleanUrlAfterNav({String path = '/'}) {
    if (!kIsWeb) return;

    void setViaHistory() {
      replaceBrowserPath(path);
    }

    // 1) Do it now…
    setViaHistory();

    // 2) …and once the next frame lands, also tell Flutter’s Router.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        SystemNavigator.routeInformationUpdated(
          uri: Uri.parse(path),
          replace: true,
        );
      } catch (e) {
        debug('routeInformationUpdated failed (non-router app?): $e');
      }
      // belt-and-suspenders in case a rebuild reverts it again
      setViaHistory();
    });
  }

  /// Call this from your subclass build to show a loading page
  Widget buildLoadingScaffold({String? title}) {
    return Scaffold(
      body: Center(
        child: FuturisticLoading(
          messages: [
            context.tr('redirecting'),
            context.tr('pleaseWaitRedirect'),
          ],
          isActive: true,
          transparentBackground: true,
        ),
      ),
    );
  }
}
