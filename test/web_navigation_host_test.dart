import 'package:certifications/core/utils/web_navigation_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Browser extends RouteInformationProvider with ChangeNotifier {
  RouteInformation _value = RouteInformation(uri: Uri.parse('/v1/dashboard'));
  final reports = <String>[];
  @override
  RouteInformation get value => _value;
  @override
  void routerReportsNewRouteInformation(
    RouteInformation information, {
    RouteInformationReportingType type = RouteInformationReportingType.none,
  }) {
    // Match PlatformRouteInformationProvider: same browser URI is replace,
    // not push, when Router reports a completed external traversal.
    if (type == RouteInformationReportingType.navigate ||
        (type == RouteInformationReportingType.none &&
            information.uri != _value.uri)) {
      reports.add(information.uri.toString());
    }
    _value = information;
  }

  void traverse(String path) {
    _value = RouteInformation(uri: Uri.parse(path));
    notifyListeners();
  }
}

void main() {
  testWidgets(
    'browser back and forward render without adding history entries',
    (tester) async {
      final key = GlobalKey<NavigatorState>();
      final browser = _Browser();
      final host = WebNavigationHost(
        navigatorKey: key,
        routeFactory: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => Scaffold(body: Text(settings.name!)),
        ),
        observers: const [],
        initialPath: '/v1/dashboard',
      );
      await tester.pumpWidget(
        MaterialApp.router(
          routerDelegate: host,
          routeInformationParser: const WebPathParser(),
          routeInformationProvider: browser,
        ),
      );
      await tester.pumpAndSettle();
      for (final path in ['/v1/studies', '/v1/history', '/v1/certificates']) {
        key.currentState!.pushNamed(path);
        await tester.pumpAndSettle();
        expect(find.text(path), findsOneWidget);
      }
      expect(browser.reports.last, '/v1/certificates');
      final count = browser.reports.length;
      for (final path in [
        '/v1/history',
        '/v1/certificates',
        '/v1/history',
        '/v1/studies',
        '/v1/history',
      ]) {
        browser.traverse(path);
        await tester.pumpAndSettle();
        expect(find.text(path), findsOneWidget);
        expect(host.currentConfiguration, path);
        expect(
          browser.reports.length,
          count,
          reason: 'a traversal must not create a new history entry',
        );
      }
      await tester.pumpWidget(const SizedBox());
      host.dispose();
      browser.dispose();
    },
  );
}
