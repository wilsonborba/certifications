import 'package:certifications/domain/models/study.dart';

class ReportProject {
  const ReportProject({
    required this.slug,
    required this.name,
    required this.reportCount,
  });
  final String slug, name;
  final int reportCount;
  factory ReportProject.fromJson(Map<String, dynamic> value) {
    if (value['slug'] is! String ||
        value['name'] is! String ||
        value['report_count'] is! int ||
        (value['report_count'] as int) < 0) {
      throw const FormatException('Invalid Reports project');
    }
    return ReportProject(
      slug: value['slug'],
      name: value['name'],
      reportCount: value['report_count'],
    );
  }
}

class ReportSearchItem extends ReportPickerItem {
  const ReportSearchItem({
    required super.project,
    required super.report,
    required super.title,
    required super.isRestricted,
    required this.canView,
  });
  final bool canView;
  factory ReportSearchItem.fromJson(Map<String, dynamic> value) {
    if (value['project'] is! String ||
        value['slug'] is! String ||
        value['title'] is! String ||
        value['can_view'] is! bool) {
      throw const FormatException('Invalid Reports search result');
    }
    return ReportSearchItem(
      project: value['project'],
      report: value['slug'],
      title: value['title'],
      canView: value['can_view'],
      isRestricted: value['visibility'] != 'public',
    );
  }
}

class ReportsDiscoveryPage<T> {
  const ReportsDiscoveryPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });
  final List<T> items;
  final int page, pageSize, total;
  bool get hasNext => page * pageSize < total;
  factory ReportsDiscoveryPage.fromJson(
    Map<String, dynamic> value,
    T Function(Map<String, dynamic>) decode,
  ) {
    if (value['items'] is! List ||
        value['page'] is! int ||
        value['page_size'] is! int ||
        value['total'] is! int ||
        value['page'] < 1 ||
        value['page_size'] < 1 ||
        value['page_size'] > 100 ||
        value['total'] < 0 ||
        (value['items'] as List).length > value['page_size']) {
      throw const FormatException('Invalid Reports discovery page');
    }
    return ReportsDiscoveryPage(
      items: (value['items'] as List)
          .map((item) => decode((item as Map).cast<String, dynamic>()))
          .toList(growable: false),
      page: value['page'],
      pageSize: value['page_size'],
      total: value['total'],
    );
  }
}
