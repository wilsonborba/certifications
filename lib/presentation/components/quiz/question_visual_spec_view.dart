import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:flutter/material.dart';
import 'package:reports_view/reports_view.dart' as reports;

/// Deterministic model parsed from a question `visual_spec` payload.
class ParsedQuestionVisualSpec {
  const ParsedQuestionVisualSpec({
    required this.title,
    required this.subtitle,
    required this.visual,
    required this.page,
    required this.slot,
  });

  final String title;
  final String? subtitle;
  final reports.Visual visual;
  final reports.DatasetPage page;
  final reports.Slot slot;

  static const Set<reports.Visual> _supportedVisuals = {
    reports.Visual.bar,
    reports.Visual.hbar,
    reports.Visual.groupedBar,
    reports.Visual.stackedBar,
    reports.Visual.line,
    reports.Visual.area,
    reports.Visual.donut,
    reports.Visual.table,
    reports.Visual.layeredDag,
    reports.Visual.flowchart,
  };

  static const Set<String> _numericTypes = {
    'integer',
    'int',
    'float',
    'double',
    'number',
    'percent',
    'percentage',
  };

  static const List<String> _dimensionMappingKeys = [
    'source',
    'edge_source',
    'from',
    'node_id',
    'x',
    'dimension',
    'dimensions',
    'category',
    'label',
    'stage',
    'target',
    'edge_target',
    'to',
    'parent_id',
    'series',
    'group',
    'stack',
  ];

  static const List<String> _measureMappingKeys = [
    'y',
    'measure',
    'measures',
    'value',
    'values',
    'metric',
    'weight',
    'share',
    'size',
  ];

  /// Deterministically converts a backend `visual_spec` map into a bounded
  /// `reports_view` [DatasetPage] and [Slot]. Returns `null` only when the
  /// spec has no usable rows.
  static ParsedQuestionVisualSpec? tryParse(Map<String, dynamic> spec) {
    final rawRows = spec['rows'];
    if (rawRows is! List || rawRows.isEmpty) return null;
    final rows = <Map<String, dynamic>>[];
    for (final entry in rawRows) {
      if (entry is Map) {
        rows.add(Map<String, dynamic>.from(entry));
      }
    }
    if (rows.isEmpty) return null;

    final title = _stringOf(spec['title']);
    final subtitle = _optionalStringOf(spec['subtitle']);
    final requestedName = _stringOf(spec['visual']);
    var visual = _resolveRequestedVisual(requestedName);

    final rawMapping = spec['mapping'] is Map
        ? Map<String, dynamic>.from(spec['mapping'] as Map)
        : const <String, dynamic>{};

    final mappedDimensions = _extractMappingFields(
      rawMapping,
      _dimensionMappingKeys,
    );
    final mappedMeasures = _extractMappingFields(
      rawMapping,
      _measureMappingKeys,
    );

    final fields = _parseFields(
      spec['fields'],
      rows: rows,
      mappedDimensions: mappedDimensions.toSet(),
      mappedMeasures: mappedMeasures.toSet(),
    );
    if (fields.isEmpty) return null;

    final fieldByName = {for (final field in fields) field.name: field};
    var dimensions = [
      for (final name in mappedDimensions)
        if (fieldByName.containsKey(name)) name,
    ];
    if (dimensions.isEmpty) {
      dimensions = [
        for (final field in fields)
          if (field.isDimension) field.name,
      ];
    }

    var measures = [
      for (final name in mappedMeasures)
        if (fieldByName.containsKey(name) && fieldByName[name]!.isNumeric) name,
    ];
    if (measures.isEmpty) {
      measures = [
        for (final field in fields)
          if (!field.isDimension && field.isNumeric) field.name,
      ];
    }

    var effectiveFields = List<reports.FieldInfo>.from(fields);
    var effectiveRows = List<Map<String, dynamic>>.from(rows);

    // Directed diagrams (layeredDag / flowchart) may supply edge dimensions
    // without an explicit numeric weight column. Add a deterministic unit
    // weight measure so DiagramCatalogChart renders rather than falling back.
    if ((visual == reports.Visual.layeredDag ||
            visual == reports.Visual.flowchart) &&
        dimensions.isNotEmpty &&
        measures.isEmpty) {
      const syntheticWeight = '_edge_weight';
      effectiveFields = [
        ...effectiveFields,
        const reports.FieldInfo(
          name: syntheticWeight,
          label: 'Weight',
          type: 'integer',
          role: 'measure',
        ),
      ];
      effectiveRows = [
        for (final row in effectiveRows) {...row, syntheticWeight: 1},
      ];
      measures = const [syntheticWeight];
    }

    // Wide stacked bar specs (1 category dimension + 2 or more measures) pivot
    // cleanly into long [category, series, value] rows for StackedBarChart.
    if (visual == reports.Visual.stackedBar &&
        dimensions.length == 1 &&
        measures.length >= 2) {
      final categoryField = fieldByName[dimensions.first]!;
      final firstMeasure = fieldByName[measures.first]!;
      const seriesKey = '_series';
      const valueKey = '_value';
      final pivotedRows = <Map<String, dynamic>>[];
      for (final row in effectiveRows) {
        final categoryValue = row[categoryField.name];
        for (final measureName in measures) {
          final measureField = fieldByName[measureName]!;
          final numeric = _asFiniteDouble(row[measureName]);
          if (numeric == null) continue;
          pivotedRows.add({
            categoryField.name: categoryValue,
            seriesKey: measureField.label,
            valueKey: numeric,
          });
        }
      }
      if (pivotedRows.isNotEmpty) {
        effectiveFields = [
          categoryField,
          const reports.FieldInfo(
            name: seriesKey,
            label: 'Series',
            type: 'string',
            role: 'dimension',
          ),
          reports.FieldInfo(
            name: valueKey,
            label: firstMeasure.label,
            type: firstMeasure.type,
            role: 'measure',
            unit: firstMeasure.unit,
            decimals: firstMeasure.decimals,
          ),
        ];
        effectiveRows = pivotedRows;
        dimensions = [categoryField.name, seriesKey];
        measures = const [valueKey];
      }
    }

    visual = _safeVisualForData(
      visual: visual,
      fields: effectiveFields,
      rows: effectiveRows,
      dimensions: dimensions,
      measures: measures,
    );

    final descriptor = reports.DatasetDescriptor(
      datasetId: 'question_visual_spec',
      title: title,
      description: subtitle ?? '',
      equation: null,
      fields: effectiveFields,
      filters: const [],
      meta: const reports.DatasetMeta(),
    );
    final page = reports.DatasetPage(
      descriptor: descriptor,
      rows: effectiveRows,
      offset: 0,
      limit: effectiveRows.length,
      totalRows: effectiveRows.length,
    );
    final slot = reports.Slot(
      descriptor.datasetId,
      visual: visual,
      dimensions: visual == reports.Visual.table ? const [] : dimensions,
      measures: visual == reports.Visual.table ? const [] : measures,
    );
    return ParsedQuestionVisualSpec(
      title: title,
      subtitle: subtitle,
      visual: visual,
      page: page,
      slot: slot,
    );
  }

  static reports.Visual _resolveRequestedVisual(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return reports.Visual.table;
    if (trimmed == 'pie') return reports.Visual.donut;
    if (trimmed == 'rankingBar' || trimmed == 'ranking_bar') {
      return reports.Visual.hbar;
    }
    final resolved = reports.VisualChooser.visualFromName(trimmed);
    if (_supportedVisuals.contains(resolved)) return resolved;
    return reports.Visual.table;
  }

  static reports.Visual _safeVisualForData({
    required reports.Visual visual,
    required List<reports.FieldInfo> fields,
    required List<Map<String, dynamic>> rows,
    required List<String> dimensions,
    required List<String> measures,
  }) {
    if (visual == reports.Visual.table) return reports.Visual.table;
    if (dimensions.isEmpty || measures.isEmpty) return reports.Visual.table;

    final primaryMeasure = measures.first;
    final finiteValues = <double>[];
    for (final row in rows) {
      final value = _asFiniteDouble(row[primaryMeasure]);
      if (value != null) finiteValues.add(value);
    }

    if (visual == reports.Visual.layeredDag ||
        visual == reports.Visual.flowchart) {
      final hasEdgeLabel = rows.any((row) {
        final raw = row[dimensions.first];
        return raw != null && '$raw'.trim().isNotEmpty;
      });
      return hasEdgeLabel ? visual : reports.Visual.table;
    }

    if (finiteValues.isEmpty) return reports.Visual.table;

    if (visual == reports.Visual.stackedBar && dimensions.length < 2) {
      return measures.length >= 2
          ? reports.Visual.groupedBar
          : reports.Visual.bar;
    }

    if (visual == reports.Visual.donut) {
      final positiveSum = finiteValues
          .where((v) => v > 0)
          .fold<double>(0, (sum, v) => sum + v);
      if (positiveSum <= 0 || finiteValues.any((v) => v < 0)) {
        return reports.Visual.hbar;
      }
    }

    if ((visual == reports.Visual.line || visual == reports.Visual.area) &&
        rows.length < 2) {
      return reports.Visual.bar;
    }

    return visual;
  }

  static List<reports.FieldInfo> _parseFields(
    Object? rawFields, {
    required List<Map<String, dynamic>> rows,
    required Set<String> mappedDimensions,
    required Set<String> mappedMeasures,
  }) {
    final fields = <reports.FieldInfo>[];
    final seen = <String>{};
    if (rawFields is List) {
      for (final raw in rawFields) {
        if (raw is! Map) continue;
        final map = Map<String, dynamic>.from(raw);
        final name = _stringOf(map['name']);
        if (name.isEmpty || !seen.add(name)) continue;
        final label = _optionalStringOf(map['label']) ?? name;
        final type = _normalizeFieldType(
          _optionalStringOf(map['type']),
          name,
          rows,
        );
        final explicitRole = _optionalStringOf(map['role'])?.toLowerCase();
        final role = switch (explicitRole) {
          'dimension' || 'measure' => explicitRole!,
          _ =>
            mappedDimensions.contains(name)
                ? 'dimension'
                : mappedMeasures.contains(name)
                ? 'measure'
                : _isNumericType(type)
                ? 'measure'
                : 'dimension',
        };
        fields.add(
          reports.FieldInfo(
            name: name,
            label: label,
            type: type,
            role: role,
            unit: _optionalStringOf(map['unit']),
            decimals: (map['decimals'] as num?)?.toInt(),
            missingMeans: _optionalStringOf(map['missing_means']) ?? 'no_data',
          ),
        );
      }
    }
    if (fields.isNotEmpty) return fields;

    for (final row in rows) {
      for (final key in row.keys) {
        if (!seen.add(key)) continue;
        final type = _normalizeFieldType(null, key, rows);
        final role = mappedDimensions.contains(key)
            ? 'dimension'
            : mappedMeasures.contains(key)
            ? 'measure'
            : _isNumericType(type)
            ? 'measure'
            : 'dimension';
        fields.add(
          reports.FieldInfo(name: key, label: key, type: type, role: role),
        );
      }
    }
    return fields;
  }

  static List<String> _extractMappingFields(
    Map<String, dynamic> mapping,
    List<String> orderedKeys,
  ) {
    final out = <String>[];
    final seen = <String>{};
    for (final key in orderedKeys) {
      final value = mapping[key];
      if (value is String && value.trim().isNotEmpty) {
        final name = value.trim();
        if (seen.add(name)) out.add(name);
      } else if (value is List) {
        for (final item in value) {
          final name = '$item'.trim();
          if (name.isNotEmpty && seen.add(name)) out.add(name);
        }
      }
    }
    return out;
  }

  static String _normalizeFieldType(
    String? rawType,
    String fieldName,
    List<Map<String, dynamic>> rows,
  ) {
    final normalized = rawType?.trim().toLowerCase();
    switch (normalized) {
      case 'string':
      case 'text':
      case 'category':
        return 'string';
      case 'integer':
      case 'int':
        return 'integer';
      case 'float':
      case 'double':
      case 'number':
      case 'decimal':
        return 'float';
      case 'percent':
      case 'percentage':
        return 'percent';
      case 'date':
        return 'date';
      case 'datetime':
      case 'timestamp':
        return 'datetime';
      case 'hour':
        return 'hour';
    }
    var hasInt = false;
    var hasDouble = false;
    for (final row in rows) {
      final value = row[fieldName];
      if (value == null) continue;
      if (value is int) {
        hasInt = true;
      } else if (value is num) {
        hasDouble = true;
      } else if (value is String) {
        final trimmed = value.trim();
        if (trimmed.isEmpty) continue;
        if (int.tryParse(trimmed) != null) {
          hasInt = true;
        } else if (double.tryParse(trimmed) != null) {
          hasDouble = true;
        } else {
          return 'string';
        }
      } else {
        return 'string';
      }
    }
    if (hasDouble) return 'float';
    if (hasInt) return 'integer';
    return 'string';
  }

  static bool _isNumericType(String type) => _numericTypes.contains(type);

  static double? _asFiniteDouble(Object? value) {
    if (value is num) {
      final d = value.toDouble();
      return d.isFinite ? d : null;
    }
    if (value is String) {
      final d = double.tryParse(value.trim());
      return d != null && d.isFinite ? d : null;
    }
    return null;
  }

  static String _stringOf(Object? value) => value is String ? value.trim() : '';

  static String? _optionalStringOf(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

/// Renders a validated model-generated `visual_spec` deterministically using
/// `reports_view` charts, tables, and diagrams in light and dark themes.
class QuestionVisualSpecView extends StatelessWidget {
  const QuestionVisualSpecView({
    super.key,
    required this.visualSpec,
    this.compact = false,
  });

  final Map<String, dynamic> visualSpec;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final parsed = ParsedQuestionVisualSpec.tryParse(visualSpec);
    if (parsed == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = SemanticPalette.of(context);
    final heading = parsed.title.isNotEmpty
        ? parsed.title
        : context.tr('questionVisualTitle');

    return Container(
      key: const Key('question-visual-spec-card'),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: semantic.infoBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _iconForVisual(parsed.visual),
                    size: 18,
                    color: semantic.info,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        heading,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (parsed.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          parsed.subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('visual-spec-enlarge'),
                  tooltip: context.tr('visualSpecEnlarge'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _openFullDialog(context, parsed, heading),
                  icon: const Icon(Icons.open_in_full, size: 18),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
          Padding(
            padding: EdgeInsets.all(compact ? 12 : 16),
            child: _withPalette(context, _buildChartBody(parsed, full: false)),
          ),
        ],
      ),
    );
  }

  Widget _buildChartBody(
    ParsedQuestionVisualSpec parsed, {
    required bool full,
  }) {
    final chartHeight = full
        ? 440.0
        : switch (parsed.visual) {
            reports.Visual.table => null,
            reports.Visual.hbar => null,
            reports.Visual.donut => null,
            _ => compact ? 210.0 : 270.0,
          };
    return reports.VisualChooser.build(
      parsed.page,
      parsed.slot,
      full: full,
      height: chartHeight,
      frame: full ? 520 : 380,
    );
  }

  Future<void> _openFullDialog(
    BuildContext context,
    ParsedQuestionVisualSpec parsed,
    String heading,
  ) => showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final scheme = theme.colorScheme;
      final size = MediaQuery.sizeOf(dialogContext);
      final maxDialogWidth = (size.width - 48).clamp(300.0, 1040.0);
      final maxDialogHeight = (size.height - 96).clamp(320.0, 720.0);
      return Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: maxDialogWidth,
            maxHeight: maxDialogHeight,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            heading,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (parsed.subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              parsed.subtitle!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: dialogContext.tr('close'),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: _withPalette(
                    dialogContext,
                    _buildChartBody(parsed, full: true),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  static Widget _withPalette(BuildContext context, Widget child) {
    final theme = Theme.of(context);
    if (theme.extension<reports.ReportPalette>() != null) return child;
    final tokens = AsodyaThemeExtension.of(context).colors;
    final isDark = theme.brightness == Brightness.dark;
    final fallback = reports.ReportPalette(
      canvas: tokens.canvas,
      surface: tokens.surfaceL1,
      surfaceAlt: tokens.surfaceL2,
      border: tokens.border,
      textPrimary: tokens.inkPrimary,
      textMuted: tokens.inkMuted,
      accent: tokens.brandPurple,
      onAccent: tokens.onBrandPurple,
      positive: tokens.semantic.success.accent,
      warning: tokens.semantic.warning.accent,
      negative: tokens.semantic.danger.accent,
      info: tokens.semantic.info.accent,
      caution: tokens.semantic.caution.accent,
      series: isDark
          ? const [
              AsodyaColors.brandPurpleDark,
              AsodyaColors.brandCyanDark,
              AsodyaColors.brandGreenDark,
              Color(0xFF60A5FA),
              Color(0xFFF43F5E),
              Color(0xFF2DD4BF),
              Color(0xFFA78BFA),
              AsodyaColors.darkInkMuted,
            ]
          : const [
              AsodyaColors.brandPurpleLight,
              AsodyaColors.brandCyanLight,
              AsodyaColors.brandGreenLight,
              Color(0xFF2563EB),
              Color(0xFFDC2626),
              Color(0xFF0D9488),
              Color(0xFF4F46E5),
              AsodyaColors.lightInkMuted,
            ],
    );
    return Theme(
      data: theme.copyWith(extensions: [...theme.extensions.values, fallback]),
      child: child,
    );
  }

  static IconData _iconForVisual(reports.Visual visual) => switch (visual) {
    reports.Visual.line || reports.Visual.area => Icons.show_chart,
    reports.Visual.donut => Icons.donut_large_outlined,
    reports.Visual.table => Icons.table_chart_outlined,
    reports.Visual.layeredDag ||
    reports.Visual.flowchart => Icons.account_tree_outlined,
    _ => Icons.bar_chart_outlined,
  };
}
