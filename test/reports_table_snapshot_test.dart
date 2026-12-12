import 'dart:ui' show ImageByteFormat;
import 'package:certifications/presentation/components/quiz/reports_table_snapshot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reports_view/reports_view.dart' as reports;

reports.DatasetPage data({int rows = 8, int columns = 2, String? longValue}) =>
    reports.DatasetPage(
      descriptor: reports.DatasetDescriptor(
        datasetId: 'fixture',
        title: 'Complete table',
        description: '',
        equation: null,
        fields: [
          for (var i = 0; i < columns; i++)
            reports.FieldInfo(
              name: 'f$i',
              label: 'Field $i',
              type: 'string',
              role: 'dimension',
              unit: i == 1 ? 'people' : null,
            ),
        ],
        filters: [],
      ),
      rows: [
        for (var row = 0; row < rows; row++)
          {
            for (var col = 0; col < columns; col++)
              'f$col': longValue ?? 'Row $row field $col',
          },
      ],
      offset: 0,
      limit: rows,
      totalRows: rows,
    );
reports.CardVisualBinding binding(int fields) => reports.CardVisualBinding(
  template: 'table',
  version: 1,
  mapping: {
    'columns': [for (var i = 0; i < fields; i++) 'f$i'],
  },
  options: const {},
);
void main() {
  testWidgets(
    'complete bounded table has no scrolling, keeps units and captures every row',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      bool? fits;
      final page = data();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                fits = ReportsTableSnapshot.fits(context, page, binding(2));
                return Center(
                  child: RepaintBoundary(
                    key: key,
                    child: SizedBox(
                      width: 800,
                      height: 480,
                      child: ReportsTableSnapshot(
                        page: page,
                        binding: binding(2),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(fits, isTrue);
      expect(find.byType(Scrollable), findsNothing);
      expect(find.text('Row 7 field 1'), findsOneWidget);
      expect(find.textContaining('people'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final bytes = await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final png = await image.toByteData(format: ImageByteFormat.png);
        image.dispose();
        return png!;
      });
      expect(bytes!.getUint32(16), 800);
      expect(bytes.getUint32(20), 480);
      expect(bytes.lengthInBytes, greaterThan(1000));
    },
  );
  for (final scenario in ['rows', 'columns', 'text']) {
    testWidgets('$scenario that exceed fixed image bounds cannot be saved', (
      tester,
    ) async {
      bool? fits;
      final page = scenario == 'rows'
          ? data(rows: 9)
          : scenario == 'columns'
          ? data(columns: 5)
          : data(rows: 8, longValue: 'W' * 1000);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              fits = ReportsTableSnapshot.fits(
                context,
                page,
                binding(scenario == 'columns' ? 5 : 2),
              );
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(fits, isFalse);
    });
  }
}
