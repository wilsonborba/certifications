import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Lets Router own browser history while retaining the existing imperative
/// Navigator and named route factory. Browser back/forward replaces the visible
/// route; it must never be reported as a new history entry by Navigator itself.
class WebNavigationHost extends RouterDelegate<String>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<String> {
  WebNavigationHost({
    required this.navigatorKey,
    required this.routeFactory,
    required this.observers,
    required String initialPath,
  }) : _path = initialPath {
    _observer = _WebRouteObserver(_changed);
  }

  @override
  final GlobalKey<NavigatorState> navigatorKey;
  final RouteFactory routeFactory;
  final List<NavigatorObserver> observers;
  late final NavigatorObserver _observer;
  String _path;
  bool _disposed = false;

  @override
  String get currentConfiguration => _path;

  void _changed(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name == null || name == _path) return;
    _path = name;
    // Navigator calls observers while its tree is locked. Router may rebuild
    // once that operation has finished.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  Future<void> setNewRoutePath(String configuration) {
    if (configuration != _path) {
      _path = configuration;
      // Do not await the pushed route's result: it completes only on pop.
      navigatorKey.currentState?.pushReplacementNamed(configuration);
    }
    return SynchronousFuture<void>(null);
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    reportsRouteUpdateToEngine: false,
    initialRoute: _path,
    onGenerateInitialRoutes: (_, name) => [
      routeFactory(RouteSettings(name: name))!,
    ],
    onGenerateRoute: routeFactory,
    observers: [...observers, _observer],
  );

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class WebPathParser extends RouteInformationParser<String> {
  const WebPathParser();
  @override
  Future<String> parseRouteInformation(RouteInformation routeInformation) =>
      SynchronousFuture(routeInformation.uri.toString());
  @override
  RouteInformation restoreRouteInformation(String configuration) =>
      RouteInformation(uri: Uri.parse(configuration));
}

class _WebRouteObserver extends NavigatorObserver {
  _WebRouteObserver(this.changed);
  final void Function(Route<dynamic>?) changed;
  @override
  void didChangeTop(
    Route<dynamic> topRoute,
    Route<dynamic>? previousTopRoute,
  ) => changed(topRoute);
}
