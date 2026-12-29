// lib/core/utils/my_redirect_widget.dart
// Minimal redirect widget that uses the safe helper in my_route_parser.dart.

import 'package:certifications/core/utils/my_logs.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:flutter/material.dart';
import 'package:certifications/domain/services/api_asodya_manager.dart';
import 'package:certifications/core/utils/my_router_parser.dart';
import 'package:certifications/domain/services/pending_intent_store.dart';
import 'package:certifications/domain/services/session_service.dart';

/// Clears cookies + local storage. Call this for Logout.
Future<void> clearSessionArtifacts() async {
  SessionService.instance.clear();
  try {
    await ApiAsodyaManager().logOut().timeout(const Duration(seconds: 8));
  } catch (e) {
    debug('backend logOut failed: $e');
  } finally {
    try {
      await clearSessionCredentials();
      await PendingIntentStore.instance.clearLastNativeRoute();
    } finally {
      SessionService.instance.clear();
    }
  }
}

Future<void> defaultLogout() async {
  await clearSessionArtifacts();
  NavigationService.reset('/');
}

void redirectToUrl(
  String url, {
  bool replace = true,
  bool removeSlash = false,
}) {
  // delegate to the web-safe implementation in my_route_parser.dart
  if (replace) {
    replaceLocation(url, removeSlash: removeSlash);
  } else {
    redirectLocation(url);
  }
}

class MyRedirectingWidget extends StatelessWidget {
  static const String route = '/';

  final String redirectUrl;

  const MyRedirectingWidget({super.key, required this.redirectUrl});

  @override
  Widget build(BuildContext context) {
    // schedule the redirect after the first frame — avoids side-effects during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      redirectToUrl(redirectUrl);
    });

    return Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class NavigationService {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static void reset(String path) {
    navigatorKey.currentState?.pushNamedAndRemoveUntil(path, (_) => false);
  }

  static void requireSignIn(String path) {
    SessionService.instance.clear();
    go(path, replace: true);
  }

  static Future<dynamic>? go(String path, {bool replace = false}) {
    final uri = Uri.tryParse(path);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        !path.startsWith('/') ||
        path.startsWith('//')) {
      throw ArgumentError.value(
        path,
        'path',
        'Expected a local application route',
      );
    }
    return replace
        ? navigatorKey.currentState?.pushReplacementNamed(path)
        : navigatorKey.currentState?.pushNamed(path);
  }

  static Future<dynamic>? push(Widget page) {
    return navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => page),
    );
  }

  static Future<dynamic>? pushReplacement(Widget page) {
    return navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute(builder: (_) => page),
    );
  }

  static void pop() {
    navigatorKey.currentState?.pop();
  }
}
