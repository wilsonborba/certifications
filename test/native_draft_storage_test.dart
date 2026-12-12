@TestOn('vm')
library;

import 'dart:io';
import 'package:certifications/dal/local/local_source_adapter_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('concurrent draft edits persist and namespaces stay separate', () async {
    final base = Directory('.cache/native-storage-test');
    await base.create(recursive: true);
    final directory = await base.createTemp('case-');
    try {
      final a = LocalSourceAdapter(namespace: 'drafts', directory: directory);
      final b = LocalSourceAdapter(namespace: 'drafts', directory: directory);
      await Future.wait(
        List.generate(20, (i) => (i.isEven ? a : b).upsert('key-$i', i)),
      );
      expect(await a.keys(), hasLength(20));
      await Future.wait(
        List.generate(10, (_) => a.update<int>('key-0', (value) => value + 1)),
      );
      expect(await b.read<int>('key-0'), 10);
      final other = LocalSourceAdapter(
        namespace: 'other',
        directory: directory,
      );
      expect(await other.keys(), isEmpty);
      final reopened = LocalSourceAdapter(
        namespace: 'drafts',
        directory: directory,
      );
      expect(await reopened.read<int>('key-19'), 19);
      await a.clearNamespace();
      expect(await b.keys(), isEmpty);
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
