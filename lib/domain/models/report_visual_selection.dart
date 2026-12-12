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
