import 'dart:async';
import 'dart:typed_data';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/dal/remote/bounded_http_read.dart';
import 'package:certifications/domain/models/attempt.dart';
import 'package:certifications/domain/models/attempt_visual.dart';
import 'package:certifications/domain/services/attempt_visual_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'fixtures/attempt_reference_png.dart';

class StreamClient extends http.BaseClient {
  StreamClient(this.response);
  final http.StreamedResponse Function(http.BaseRequest) response;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      response(request);
}

const ref = AttemptVisualReference(
  id: 'visual-1',
  mimeType: 'image/png',
  createdAt: 1,
);
void main() {
  test(
    'neutral attempt parser retains reference IDs without any author fields',
    () {
      final q = AttemptQuestion.fromJson({
        'question_id': 'q',
        'question_version_id': 'pinned-v',
        'language': 'en',
        'origin': 'generated',
        'prompt': 'Neutral',
        'alternatives': [
          {'id': 'a', 'text': 'First'},
        ],
        'visuals': [
          {
            'id': 'visual-1',
            'mime_type': 'image/png',
            'created_at': 1,
            'url': 'https://untrusted.invalid/private',
          },
        ],
      });
      expect(q.visuals.single.id, 'visual-1');
      expect(q.questionVersionId, 'pinned-v');
      expect(AttemptVisualReference.parse(null), isEmpty);
      expect(
        () => AttemptVisualReference.parse(List.filled(65, {})),
        throwsFormatException,
      );
    },
  );
  test(
    'loads only pinned trusted endpoint with auth adapter and redirects disabled',
    () async {
      final requests = <http.BaseRequest>[];
      final service = AttemptVisualService(
        adapter: ApiAdapter(
          client: StreamClient((r) {
            requests.add(r);
            return http.StreamedResponse(
              Stream.value(referencePng()),
              200,
              headers: {'content-type': 'image/png'},
            );
          }),
        ),
      );
      final data = await service.load(
        attemptId: 'attempt',
        questionVersionId: 'pinned-version',
        visual: ref,
      );
      expect(
        requests.single.url.path,
        '/apps/certifications/v1/attempts/attempt/question_versions/pinned-version/visuals/visual-1',
      );
      expect(requests.single.followRedirects, isFalse);
      expect(requests.single.headers['Accept'], 'image/png');
      expect(data.width, 2);
      expect(data.height, 2);
      expect(data.bytes, referencePng());
    },
  );
  test(
    'rejects redirects and size while streaming without reading later chunks',
    () async {
      var chunksRead = 0;
      Stream<List<int>> chunks() async* {
        for (final n in [8, 9, 10]) {
          chunksRead++;
          yield List.filled(n, 0);
        }
      }

      final client = StreamClient((r) => http.StreamedResponse(chunks(), 200));
      await expectLater(
        readBoundedHttpResponse(
          client: client,
          url: Uri.parse('https://api.example.invalid/ref'),
          headers: {},
          maxBytes: 16,
          timeout: const Duration(seconds: 1),
        ),
        throwsFormatException,
      );
      expect(chunksRead, 2);
      final redirect = StreamClient((r) {
        expect(r.followRedirects, isFalse);
        return http.StreamedResponse(
          const Stream.empty(),
          302,
          headers: {'location': 'https://untrusted.invalid'},
        );
      });
      await expectLater(
        readBoundedHttpResponse(
          client: redirect,
          url: Uri.parse('https://api.example.invalid/ref'),
          headers: {'X-Test-Session': 'fixture'},
          maxBytes: 16,
          timeout: const Duration(seconds: 1),
        ),
        throwsFormatException,
      );
    },
  );
  test('rejects oversized headers, nonPNG and excessive dimensions', () async {
    for (final mode in ['size', 'mime', 'dimensions']) {
      var bytes = referencePng();
      if (mode == 'dimensions') {
        bytes = Uint8List.fromList(bytes);
        ByteData.sublistView(bytes).setUint32(16, 4097);
      }
      final service = AttemptVisualService(
        adapter: ApiAdapter(
          client: StreamClient(
            (r) => http.StreamedResponse(
              Stream.value(bytes),
              200,
              contentLength: mode == 'size'
                  ? AttemptVisualService.maxBytes + 1
                  : bytes.length,
              headers: {
                'content-type': mode == 'mime' ? 'text/html' : 'image/png',
              },
            ),
          ),
        ),
      );
      await expectLater(
        service.load(attemptId: 'attempt', questionVersionId: 'v', visual: ref),
        throwsFormatException,
      );
    }
  });
  test(
    'owner errors stay status errors and cannot load an arbitrary URI',
    () async {
      for (final status in [401, 404, 503]) {
        final service = AttemptVisualService(
          adapter: ApiAdapter(
            client: MockClient((r) async => http.Response('', status)),
          ),
        );
        await expectLater(
          service.load(
            attemptId: 'attempt',
            questionVersionId: 'v',
            visual: ref,
          ),
          throwsA(
            isA<AttemptVisualException>().having(
              (e) => e.statusCode,
              'status',
              status,
            ),
          ),
        );
      }
      final requests = <Uri>[];
      final service = AttemptVisualService(
        adapter: ApiAdapter(
          client: MockClient((r) async {
            requests.add(r.url);
            return http.Response.bytes(
              referencePng(),
              200,
              headers: {'content-type': 'image/png'},
            );
          }),
        ),
      );
      await service.load(
        attemptId: 'https://untrusted.invalid',
        questionVersionId: '../../latest',
        visual: ref,
      );
      expect(requests.single.host, isNot('untrusted.invalid'));
      expect(requests.single.path, contains('question_versions/'));
    },
  );
  test('external cancellation aborts a pending authenticated read', () async {
    final cancel = Completer<void>(), gate = Completer<http.StreamedResponse>();
    final client = MockClient.streaming((r, _) async => gate.future);
    final request = readBoundedHttpResponse(
      client: client,
      url: Uri.parse('https://api.example.invalid/ref'),
      headers: {},
      maxBytes: 16,
      timeout: const Duration(seconds: 1),
      cancel: cancel.future,
    );
    cancel.complete();
    await expectLater(request, throwsA(isA<http.RequestAbortedException>()));
    gate.complete(http.StreamedResponse(const Stream.empty(), 200));
  });
}
