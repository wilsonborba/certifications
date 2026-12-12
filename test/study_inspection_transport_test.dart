import 'dart:async';
import 'dart:convert';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/services/study_api_service.dart';
import 'package:certifications/domain/models/study.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _StreamClient extends http.BaseClient {
  _StreamClient(this.bytes);
  final Stream<List<int>> bytes;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(
        bytes,
        200,
        headers: const {'content-type': 'text/event-stream'},
      );
}

StudyApiService service(Stream<List<int>> bytes) => StudyApiService(
  adapter: ApiAdapter(
    client: _StreamClient(bytes),
    csrfTokenProvider: () => null,
  ),
);
void main() {
  test('complete releases a stream which never sends EOF', () async {
    var cancelled = false;
    final stream = StreamController<List<int>>(
      onCancel: () {
        cancelled = true;
      },
    );
    final events = <String>[];
    final result = service(
      stream.stream,
    ).streamAnalysis('fixture', onEvent: (e) => events.add(e.name));
    stream.add(
      utf8.encode(
        'event: stage\ndata: {"stage":"preparing_sources"}\n\nevent: complete\ndata: {"inspected_sources":0}\n\n',
      ),
    );
    await result.timeout(const Duration(seconds: 2));
    expect(events, ['stage', 'complete']);
    expect(cancelled, isTrue);
    await stream.close();
  });
  test(
    'fragmented UTF8 and line delimiters preserve exact event delivery',
    () async {
      final bytes = utf8.encode(
        'event: source_inspected\r\ndata: {"source_kind":"upload","text_char_count":3,"label":"ไทย"}\r\n\r\nevent: complete\ndata: {"inspected_sources":1}\n\n',
      );
      final events = <StudyAnalysisEvent>[];
      await service(
        Stream.fromIterable(bytes.map((v) => [v])),
      ).streamAnalysis('fixture', onEvent: events.add);
      expect(events.map((e) => e.name), ['source_inspected', 'complete']);
      expect(events.first.data['label'], 'ไทย');
    },
  );
  for (final tail in ['', 'event: complete\ndata: {"inspected_sources":0}']) {
    test(
      'EOF without a fully delimited terminal event fails closed (${tail.isEmpty})',
      () async {
        final events = <String>[];
        await expectLater(
          service(
            Stream.value(utf8.encode('event: stage\ndata: {}\n\n$tail')),
          ).streamAnalysis('fixture', onEvent: (e) => events.add(e.name)),
          throwsFormatException,
        );
        expect(events, ['stage']);
      },
    );
  }
  test(
    'oversized structural stream is bounded before line buffering',
    () async {
      await expectLater(
        service(Stream.value(List.filled(1024 * 1024 + 1, 65))).streamAnalysis(
          'fixture',
          onEvent: (_) => fail('No event should be dispatched'),
        ),
        throwsFormatException,
      );
    },
  );
}
