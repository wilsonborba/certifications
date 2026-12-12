import 'package:certifications/domain/models/report_visual_selection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reports_view/reports_view.dart';

void main() {
  const descriptor = DatasetDescriptor(
    datasetId: 'counts',
    title: 'Counts',
    description: '',
    equation: null,
    fields: [
      FieldInfo(
        name: 'category',
        label: 'Category',
        type: 'string',
        role: 'dimension',
      ),
      FieldInfo(
        name: 'value',
        label: 'Value',
        type: 'integer',
        role: 'measure',
        unit: 'people',
      ),
    ],
    filters: [],
  );
  const template = VisualTemplate(
    templateId: 'bar',
    version: 2,
    kind: 'chart',
    visual: 'bar',
    title: 'Bar',
    slots: [
      TemplateSlot(slotName: 'x', role: 'dimension', acceptedTypes: ['string']),
      TemplateSlot(slotName: 'y', role: 'measure', acceptedTypes: ['integer']),
    ],
    options: [
      TemplateOption(
        optionName: 'labels',
        valueType: 'bool',
        defaultValue: 'true',
      ),
      TemplateOption(optionName: 'digits', valueType: 'int', defaultValue: '2'),
    ],
  );
  test(
    'unambiguous typed mapping and options validate against published version',
    () {
      final binding = ReportVisualSelection.initial(template, descriptor);
      expect(binding.mapping, {
        'x': ['category'],
        'y': ['value'],
      });
      expect(
        TemplateValidator.validate(template, binding, descriptor).isValid,
        isTrue,
      );
      expect(ReportVisualSelection.typedOptions(template, binding), {
        'labels': true,
        'digits': 2,
      });
    },
  );
  test('ambiguous fields are not silently guessed', () {
    final fields = DatasetDescriptor(
      datasetId: 'counts',
      title: 'Counts',
      description: '',
      equation: null,
      fields: [
        ...descriptor.fields,
        const FieldInfo(
          name: 'other',
          label: 'Other',
          type: 'integer',
          role: 'measure',
        ),
      ],
      filters: [],
    );
    final binding = ReportVisualSelection.initial(template, fields);
    expect(binding.mapping.containsKey('y'), isFalse);
    expect(
      TemplateValidator.validate(template, binding, fields).isValid,
      isFalse,
    );
  });
  test(
    'unsupported diagrams are explicit and native tables/cards are supported',
    () {
      for (final visual in ['table', 'kpi', 'sankey', 'bar', 'line']) {
        expect(
          ReportVisualSelection.supported(
            VisualTemplate(
              templateId: visual,
              version: 1,
              kind: 'chart',
              visual: visual,
              title: visual,
            ),
          ),
          isTrue,
        );
      }
      expect(
        ReportVisualSelection.supported(
          const VisualTemplate(
            templateId: 'unknown',
            version: 1,
            kind: 'diagram',
            visual: 'arbitrary-iframe',
            title: 'Unknown',
          ),
        ),
        isFalse,
      );
    },
  );
  test(
    'renderer uses chosen axes and metadata rather than unrelated source columns',
    () {
      final original = DatasetPage(
        descriptor: DatasetDescriptor(
          datasetId: 'counts',
          title: 'Counts',
          description: '',
          equation: null,
          fields: [
            const FieldInfo(
              name: 'unrelated',
              label: 'Wrong axis',
              type: 'string',
              role: 'dimension',
            ),
            ...descriptor.fields,
          ],
          filters: [],
        ),
        rows: const [
          {'unrelated': 'Other', 'category': 'Chosen', 'value': 20},
        ],
        offset: 0,
        limit: 1,
        totalRows: 1,
      );
      final binding = ReportVisualSelection.initial(template, descriptor);
      final projected = ReportVisualSelection.project(
        original,
        template,
        binding,
      );
      expect(projected.descriptor.fields.map((field) => field.name), [
        'category',
        'value',
      ]);
      expect(projected.descriptor.fields.last.unit, 'people');
      expect(original.descriptor.fields.first.name, 'unrelated');
      expect(projected.rows, same(original.rows));
    },
  );
  test('fixed image rejects omitted KPI rows and scrolling bar points', () {
    const kpi = VisualTemplate(
      templateId: 'kpi',
      version: 1,
      kind: 'chart',
      visual: 'kpi',
      title: 'KPI',
      slots: [
        TemplateSlot(
          slotName: 'value',
          role: 'value',
          acceptedTypes: ['integer'],
        ),
      ],
    );
    final kpiBinding = ReportVisualSelection.initial(kpi, descriptor);
    DatasetPage rows(int count) => DatasetPage(
      descriptor: descriptor,
      rows: [
        for (var i = 0; i < count; i++) {'category': '$i', 'value': i},
      ],
      offset: 0,
      limit: count,
      totalRows: count,
    );
    expect(
      ReportVisualSelection.fitsSnapshot(rows(1), kpi, kpiBinding),
      isTrue,
    );
    expect(
      ReportVisualSelection.fitsSnapshot(rows(2), kpi, kpiBinding),
      isFalse,
    );
    final barBinding = ReportVisualSelection.initial(template, descriptor);
    expect(
      ReportVisualSelection.fitsSnapshot(rows(20), template, barBinding),
      isTrue,
    );
    expect(
      ReportVisualSelection.fitsSnapshot(rows(81), template, barBinding),
      isFalse,
    );
  });
  test('bad typed option cannot reach save', () {
    const binding = CardVisualBinding(
      template: 'bar',
      version: 2,
      mapping: {},
      options: {'labels': 'perhaps'},
    );
    expect(ReportVisualSelection.validOptions(template, binding), isFalse);
  });
}
