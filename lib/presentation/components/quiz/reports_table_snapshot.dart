import 'package:flutter/material.dart';
import 'package:reports_view/reports_view.dart' as reports;

/// An exam image has no scroll controls. Every chosen table cell must fit.
class ReportsTableSnapshot extends StatelessWidget {
  const ReportsTableSnapshot({
    required this.page,
    required this.binding,
    super.key,
  });
  final reports.DatasetPage page;
  final reports.CardVisualBinding binding;
  static List<reports.FieldInfo> fields(
    reports.DatasetPage page,
    reports.CardVisualBinding binding,
  ) {
    final names = binding.mapping.values.expand((names) => names).toSet();
    return page.descriptor.fields
        .where((field) => names.contains(field.name))
        .toList();
  }

  static TextStyle _cellStyle(BuildContext context) => Theme.of(
    context,
  ).textTheme.bodySmall!.copyWith(fontSize: 12, height: 1.25);
  static TextStyle _titleStyle(BuildContext context) => Theme.of(
    context,
  ).textTheme.titleMedium!.copyWith(fontSize: 16, height: 1.2);

  static bool fits(
    BuildContext context,
    reports.DatasetPage page,
    reports.CardVisualBinding binding,
  ) {
    final chosen = fields(page, binding);
    if (chosen.isEmpty || chosen.length > 4 || page.rows.length > 8) {
      return false;
    }
    final style = _cellStyle(context);
    double height(String value, TextStyle textStyle, double width) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: textStyle),
        textDirection: Directionality.of(context),
        textScaler: TextScaler.noScaling,
      )..layout(maxWidth: width);
      final result = painter.height;
      painter.dispose();
      return result;
    }

    final width = 760 / chosen.length - 18;
    double rowHeight(Iterable<String> values, {bool header = false}) =>
        values
            .map(
              (value) => height(
                value,
                header ? style.copyWith(fontWeight: FontWeight.bold) : style,
                width,
              ),
            )
            .fold<double>(
              0,
              (largest, value) => value > largest ? value : largest,
            ) +
        16;
    final required =
        32 +
        height(page.descriptor.title, _titleStyle(context), 760) +
        12 +
        rowHeight(chosen.map(reports.labelWithUnit), header: true) +
        page.rows
            .map(
              (row) => rowHeight(
                chosen.map(
                  (field) => reports.valueText(row[field.name], field),
                ),
              ),
            )
            .fold<double>(0, (sum, value) => sum + value) +
        page.rows.length +
        2;
    return required <= 480;
  }

  @override
  Widget build(BuildContext context) {
    final chosen = fields(page, binding);
    final scheme = Theme.of(context).colorScheme;
    Widget cell(String text, {bool header = false}) => Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: _cellStyle(
          context,
        ).copyWith(fontWeight: header ? FontWeight.bold : null),
      ),
    );
    return ColoredBox(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              page.descriptor.title,
              textScaler: TextScaler.noScaling,
              style: _titleStyle(context),
            ),
            const SizedBox(height: 12),
            Table(
              border: TableBorder.all(color: scheme.outlineVariant),
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                  ),
                  children: chosen
                      .map(
                        (field) =>
                            cell(reports.labelWithUnit(field), header: true),
                      )
                      .toList(),
                ),
                for (final row in page.rows)
                  TableRow(
                    children: chosen
                        .map(
                          (field) =>
                              cell(reports.valueText(row[field.name], field)),
                        )
                        .toList(),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
