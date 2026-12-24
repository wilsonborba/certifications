import 'dart:convert';

import 'package:certifications/domain/models/linux_update.dart';
import 'package:certifications/domain/services/macos_app_updater.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const updater = MacosAppUpdater();
  final metadata = {
    'available': true,
    'platform': 'macos',
    'version': '2.5.1',
    'build_number': 24,
    'download_url': '/apps/certifications/v1/downloads/macos/development.zip',
    'filename': 'certifications-macos-universal-development.zip',
    'size_bytes': 27980549,
    'sha256': 'a' * 64,
  };

  test(
    'reads the fixed public metadata and compares the running build',
    () async {
      final client = MockClient((request) async {
        expect(request.url, MacosAppUpdater.metadataUri);
        expect(request.headers.containsKey('authorization'), isFalse);
        return http.Response(jsonEncode({'data': metadata}), 200);
      });
      final release = (await updater.check(client))!;
      expect(release.newerThan(const LinuxBuild('2.5.0', 23)), isTrue);
      expect(release.newerThan(const LinuxBuild('2.5.2', 25)), isFalse);
      expect(release.newerThan(const LinuxBuild('2.5.1', 24)), isFalse);
    },
  );

  test('rejects a substituted download URL', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          ...metadata,
          'download_url': 'https://example.com/package.zip',
        }),
        200,
      ),
    );
    await expectLater(
      updater.check(client),
      throwsA(isA<LinuxUpdateFailure>()),
    );
  });

  test('reports unavailable channel and HTTP failure distinctly', () async {
    final unavailable = MockClient(
      (_) async => http.Response('{"available":false,"platform":"macos"}', 200),
    );
    final offline = MockClient((_) async => http.Response('', 503));
    expect(await updater.check(unavailable), isNull);
    await expectLater(
      updater.check(offline),
      throwsA(isA<LinuxUpdateFailure>()),
    );
  });
}
