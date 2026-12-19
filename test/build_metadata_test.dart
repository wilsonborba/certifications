import 'package:certifications/core/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('release footer keeps version and exact Bangkok deployment time', () {
    expect(
      Settings.formatBuildLabel('2.4.0', '2026-12-15T15:01:02Z'),
      'v2.4.0 · 2026-12-15 22:01:02 ICT',
    );
    expect(
      Settings.formatBuildLabel('2.4.0', '2026-12-15 22:01:02 +07'),
      'v2.4.0 · 2026-12-15 22:01:02 ICT',
    );
    expect(
      Settings.formatBuildLabel('2.4.0', '2026-12-15 22:01 +07'),
      'v2.4.0 · 2026-12-15 22:01:00 ICT',
    );
    expect(
      Settings.formatBuildLabel('2.4.0', '2026-12-15 22:01:02 ICT'),
      'v2.4.0 · 2026-12-15 22:01:02 ICT',
    );
    expect(
      Settings.formatBuildLabel('2.5.2', '2026-12-20T01:55:00+07:00'),
      'v2.5.2 · 2026-12-20 01:55:00 ICT',
    );
  });
  test('unbuilt development checkout never invents a deployment timestamp', () {
    expect(
      Settings.formatBuildLabel('2.4.0', 'development'),
      'v2.4.0 · development',
    );
  });
}
