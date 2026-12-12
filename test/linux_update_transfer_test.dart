@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:certifications/domain/models/linux_update.dart';
import 'package:certifications/domain/services/linux_app_updater_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class Client extends http.BaseClient {
  Client(this.respond);
  final Future<http.StreamedResponse> Function(http.BaseRequest) respond;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      respond(request);
}

void main() {
  late Directory scratch;
  setUp(() async {
    final root = Directory('.cache')..createSync(recursive: true);
    scratch = await root.createTemp('transfer-test-');
  });
  tearDown(() async => scratch.delete(recursive: true));
  test(
    'real chunks drive byte progress; fixed HTTPS request has no credentials or redirects',
    () async {
      final bytes = [1, 2, 3, 4, 5];
      final release = LinuxRelease(
        const LinuxBuild('2.1.4', 9),
        bytes.length,
        sha256.convert(bytes).toString(),
      );
      final client = Client((request) async {
        expect(request.url, LinuxRelease.bytesUri);
        expect(request.url.scheme, 'https');
        expect(request.headers, isEmpty);
        expect(request.followRedirects, false);
        return http.StreamedResponse(
          Stream.fromIterable([
            [1, 2],
            [3, 4, 5],
          ]),
          200,
          contentLength: 5,
        );
      });
      final progress = <LinuxUpdateProgress>[];
      final target = File('${scratch.path}/release.tar.gz');
      await IoLinuxUpdateBackend(
        client: client,
      ).download(release, target, progress.add);
      expect(await target.readAsBytes(), bytes);
      expect(
        progress.where((p) => p.phase == 'downloading').map((p) => p.received),
        [0, 2, 5],
      );
      expect(progress.last.phase, 'verifying');
    },
  );
  for (final kind in ['status', 'length', 'deadline', 'checksum', 'short']) {
    test(
      '$kind cancels transfer and removes partial output before retry',
      () async {
        var cancelled = false;
        final controller = StreamController<List<int>>(
          onCancel: () {
            cancelled = true;
          },
        );
        final release = LinuxRelease(
          const LinuxBuild('2.1.4', 9),
          3,
          sha256.convert([1, 2, 3]).toString(),
        );
        final client = Client(
          (_) async => http.StreamedResponse(
            controller.stream,
            kind == 'status' ? 302 : 200,
            contentLength: kind == 'length' ? 4 : null,
          ),
        );
        final updater = IoLinuxUpdateBackend(
          client: client,
          transferTimeout: const Duration(milliseconds: 40),
          requestTimeout: const Duration(milliseconds: 40),
        );
        final target = File('${scratch.path}/release.tar.gz');
        final result = updater.download(release, target, (_) {});
        if (kind == 'checksum') {
          controller.add([3, 2, 1]);
          unawaited(controller.close());
        }
        if (kind == 'short') {
          controller.add([1]);
          unawaited(controller.close());
        }
        await expectLater(
          result,
          throwsA(anyOf(isA<LinuxUpdateFailure>(), isA<TimeoutException>())),
        );
        expect(cancelled, true);
        expect(await target.exists(), false);
        if (!controller.isClosed) await controller.close();
      },
    );
  }
}
