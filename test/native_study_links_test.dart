@TestOn('vm')
library;

import 'package:certifications/domain/models/prepared_study_link.dart';
import 'package:certifications/domain/services/native_study_links.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const id = '47f185e5-8075-417b-b7e3-a499ac61cfc6';
  const https = 'https://certifications.asodya.com/v1/studies/$id';
  const linux = 'asodya-certifications://open/v1/studies/$id';
  const channel = MethodChannel('com.asodya.certifications/study_links');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test('only exact public study UUID locators are accepted', () {
    for (final input in [
      https,
      linux,
      https.replaceAll(id, id.toUpperCase()),
    ]) {
      expect(PreparedStudyLink.parse(input)?.path, '/v1/studies/$id');
    }
    for (final input in [
      '$https?intent=authoring',
      '$https#start',
      '$https/',
      '$https/questions',
      '$https\n',
      https.replaceFirst('https:', 'http:'),
      https.replaceFirst('certifications.', 'other.'),
      https.replaceFirst('.com/', '.com:443/'),
      https.replaceFirst('://', '://name@'),
      https.replaceFirst(id, 'new'),
      https.replaceFirst(id, '../$id'),
      https.replaceFirst('47', '%34%37'),
      linux.replaceFirst('open/', 'other/'),
      '/v1/studies/$id',
      'file:///v1/studies/$id',
      '$linux?rows=private',
      '$linux#generate',
    ]) {
      expect(PreparedStudyLink.parse(input), isNull, reason: input);
    }
  });

  test(
    'cold locator and warm events validate and never make API requests',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return https;
      });
      final links = NativeStudyLinks(channel: channel);
      final events = <PreparedStudyLink>[];
      final subscription = links.events.listen(events.add);
      expect((await links.start())?.studyId, id);
      expect(await links.start(), isNull);
      Future<void> send(Object? value) async {
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('openStudy', value),
          ),
          (_) {},
        );
        await Future<void>.delayed(Duration.zero);
      }

      await send('$linux?generate=true');
      await send(42);
      await send(linux);
      expect(events.map((event) => event.studyId), [id]);
      expect(calls, ['ready']);
      await subscription.cancel();
      await links.dispose();
      messenger.setMockMethodCallHandler(channel, null);
    },
  );
}
