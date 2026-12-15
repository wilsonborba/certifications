import 'package:reports_view/reports_view.dart' as reports;

/// Uses the published slot types and source field metadata. Ambiguous choices
/// remain empty, so the author must confirm the mapping instead of guessing.
class ReportVisualSelection {
  static bool supported(reports.VisualTemplate template) =>
      template.visual == 'auto' ||
      reports.VisualChooser.visualFromName(template.visual) !=
          reports.Visual.auto;

  static List<reports.FieldInfo> fieldsFor(
    reports.TemplateSlot slot,
    reports.DatasetDescriptor descriptor,
  ) => descriptor.fields
      .where(
        (field) =>
            slot.acceptedTypes.isEmpty ||
            slot.acceptedTypes.contains(field.type),
      )
      .toList();

  static reports.CardVisualBinding initial(
    reports.VisualTemplate template,
    reports.DatasetDescriptor descriptor,
  ) {
    final mapping = <String, List<String>>{};
    for (final slot in template.slots) {
      var fields = fieldsFor(slot, descriptor);
      final exactRole = fields
          .where((field) => field.role == slot.role)
          .toList();
      if (exactRole.isNotEmpty) fields = exactRole;
      if (slot.isRequired && slot.minCount == 1 && fields.length == 1) {
        mapping[slot.slotName] = [fields.single.name];
      }
    }
    return reports.CardVisualBinding(
      template: template.templateId,
      version: template.version,
      mapping: mapping,
      options: {
        for (final option in template.options)
          if (option.defaultValue.isNotEmpty)
            option.optionName: option.defaultValue,
      },
    );
  }

  /// The native renderer derives dimensions from descriptor order. Project the
  /// explicit binding into that order so an unrelated source column cannot
  /// silently become the X axis, KPI, or table column.
  static reports.DatasetPage project(
    reports.DatasetPage page,
    reports.VisualTemplate template,
    reports.CardVisualBinding binding,
  ) {
    final fields = <reports.FieldInfo>[];
    final seen = <String>{};
    for (final slot in template.slots) {
      for (final name in binding.mapping[slot.slotName] ?? const <String>[]) {
        final field = page.descriptor.field(name);
        if (field == null || !seen.add(name)) continue;
        fields.add(
          reports.FieldInfo(
            name: field.name,
            label: field.label,
            type: field.type,
            role: slot.role == 'measure' || slot.role == 'value'
                ? 'measure'
                : 'dimension',
            unit: field.unit,
            decimals: field.decimals,
            denominatorField: field.denominatorField,
            denominatorText: field.denominatorText,
            missingMeans: field.missingMeans,
          ),
        );
      }
    }
    final descriptor = page.descriptor;
    return reports.DatasetPage(
      descriptor: reports.DatasetDescriptor(
        datasetId: descriptor.datasetId,
        title: descriptor.title,
        description: descriptor.description,
        equation: descriptor.equation,
        fields: fields,
        filters: descriptor.filters,
        dataTier: descriptor.dataTier,
        canView: descriptor.canView,
        visibility: descriptor.visibility,
        meta: descriptor.meta,
      ),
      rows: page.rows,
      offset: page.offset,
      limit: page.limit,
      totalRows: page.totalRows,
      lineage: page.lineage,
      visual: binding,
      visualTemplate: template,
    );
  }

  static bool fitsSnapshot(
    reports.DatasetPage page,
    reports.VisualTemplate template,
    reports.CardVisualBinding binding,
  ) {
    final displayed = project(page, template, binding);
    final requested = template.visual == 'auto'
        ? reports.VisualChooser.auto(displayed)
        : reports.VisualChooser.visualFromName(template.visual);
    final dimensions = <String>[], measures = <String>[];
    for (final slot in template.slots) {
      (slot.role == 'measure' || slot.role == 'value' ? measures : dimensions)
          .addAll(binding.mapping[slot.slotName] ?? const []);
    }
    final resolved = reports.VisualChooser.resolve(
      displayed,
      reports.Slot(
        page.descriptor.datasetId,
        visual: requested,
        dimensions: dimensions,
        measures: measures,
      ),
    );
    if (resolved != requested) return false;
    if (requested == reports.Visual.kpi) {
      return page.rows.length == 1 && displayed.descriptor.fields.length <= 6;
    }
    if (requested == reports.Visual.hbar) return page.rows.length <= 20;
    if (requested == reports.Visual.bar || requested == reports.Visual.line) {
      return page.rows.length <= 80;
    }
    return true;
  }

  static bool validOptions(
    reports.VisualTemplate template,
    reports.CardVisualBinding binding,
  ) {
    try {
      typedOptions(template, binding);
      return true;
    } on FormatException {
      return false;
    }
  }

  static Map<String, dynamic> typedOptions(
    reports.VisualTemplate template,
    reports.CardVisualBinding binding,
  ) {
    final result = <String, dynamic>{};
    for (final entry in binding.options.entries) {
      final options = template.options.where(
        (option) => option.optionName == entry.key,
      );
      if (options.length != 1) {
        throw const FormatException('Unknown visual option');
      }
      final option = options.single;
      final value = switch (option.valueType) {
        'bool' => switch (entry.value) {
          'true' => true,
          'false' => false,
          _ => null,
        },
        'int' => int.tryParse(entry.value),
        'float' => double.tryParse(entry.value),
        'text' || 'enum' => entry.value,
        _ => null,
      };
      if (value == null ||
          (value is double && !value.isFinite) ||
          (option.allowedValues.isNotEmpty &&
              !option.allowedValues.contains(entry.value))) {
        throw const FormatException('Invalid visual option');
      }
      result[entry.key] = value;
    }
    return result;
  }
}
