import 'dart:async';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

/// Reads a trusted authenticated endpoint without following any redirect.
/// Limits are enforced while streaming, before accumulating an oversized body.
Future<http.Response> readBoundedHttpResponse({
  required http.Client client,
  required Uri url,
  required Map<String, String> headers,
  required int maxBytes,
  required Duration timeout,
  Future<void>? cancel,
}) async {
  final abort = Completer<void>();
  void stop() {
    if (!abort.isCompleted) abort.complete();
  }

  if (cancel != null) unawaited(cancel.then((_) => stop()));
  final request = http.AbortableRequest('GET', url, abortTrigger: abort.future)
    ..followRedirects = false
    ..headers.addAll(headers);
  Future<http.Response> read() async {
    final response = await client.send(request);
    if (response.statusCode >= 300 && response.statusCode < 400) {
      throw const FormatException('Reference redirects are not permitted');
    }
    if (response.statusCode != 200) {
      return http.Response('', response.statusCode, headers: response.headers);
    }
    if ((response.contentLength ?? 0) > maxBytes) {
      throw const FormatException('Reference exceeds byte limit');
    }
    final bytes = BytesBuilder(copy: false);
    var length = 0;
    await for (final chunk in response.stream) {
      length += chunk.length;
      if (length > maxBytes) {
        throw const FormatException('Reference exceeds byte limit');
      }
      bytes.add(chunk);
    }
    return http.Response.bytes(
      bytes.takeBytes(),
      response.statusCode,
      headers: response.headers,
    );
  }

  try {
    return await Future.any([
      read(),
      abort.future.then<http.Response>(
        (_) => throw http.RequestAbortedException(url),
      ),
    ]).timeout(
      timeout,
      onTimeout: () {
        stop();
        throw TimeoutException('Reference read timed out');
      },
    );
  } finally {
    stop();
  }
}
