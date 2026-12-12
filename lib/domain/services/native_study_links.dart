import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:certifications/domain/models/prepared_study_link.dart';

/// Only the native OS bridge can deliver events. Every event is validated again.
class NativeStudyLinks {
  NativeStudyLinks({MethodChannel? channel})
    : _channel =
          channel ??
          const MethodChannel('com.asodya.certifications/study_links');
  final MethodChannel _channel;
  final _events = StreamController<PreparedStudyLink>.broadcast();
  Stream<PreparedStudyLink> get events => _events.stream;
  bool _started = false;

  Future<PreparedStudyLink?> start() async {
    if (_started || kIsWeb) return null;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openStudy' && call.arguments is String) {
        final link = PreparedStudyLink.parse(call.arguments as String);
        if (link != null) _events.add(link);
      }
    });
    try {
      final initial = await _channel.invokeMethod<String>('ready');
      return initial == null ? null : PreparedStudyLink.parse(initial);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> dispose() async {
    _channel.setMethodCallHandler(null);
    await _events.close();
  }
}
