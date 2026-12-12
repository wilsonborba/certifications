import 'package:flutter/widgets.dart';
import 'location_adapter.dart';
export 'location_adapter.dart';

class MyRouteParser {
  final RouteSettings settings;

  const MyRouteParser({required this.settings});

  String get path {
    final uri = _parsedUri();
    return uri.pathSegments.isNotEmpty ? uri.pathSegments[0] : '';
  }

  List<String> get segments {
    final uri = _parsedUri();
    return uri.pathSegments;
  }

  Uri _parsedUri() {
    try {
      final name = settings.name;
      if (name != null && name.isNotEmpty) {
        return Uri.parse(name);
      }
    } catch (_) {}

    final href = getLocationHref();
    try {
      return Uri.parse(href);
    } catch (_) {
      return Uri.base;
    }
  }

  String? parsedParams(String paramsKey) {
    final uri = _parsedUri();
    return uri.queryParameters[paramsKey];
  }
}
