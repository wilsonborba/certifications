import 'package:certifications/domain/models/study.dart';

Map<String, String> reportsPreviewQuery({
  required String language,
  required String theme,
  Map<String, String> filters = const {},
}) {
  if (!const {'en', 'pt-BR', 'th'}.contains(language) ||
      !const {'light', 'dark'}.contains(theme) ||
      filters.length > 32 ||
      filters.entries.any(
        (e) =>
            !e.key.startsWith('f.') ||
            e.key.length > 128 ||
            e.value.length > 256,
      )) {
    throw const FormatException('Invalid Reports preview scope');
  }
  return {'lang': language, 'theme': theme, ...filters};
}

Uri reportsSourcePreviewUri(
  ReportDatasetPickerItem dataset, {
  required String language,
  required String theme,
  Map<String, String> filters = const {},
}) {
  if (!dataset.canView ||
      [
        dataset.project,
        dataset.report,
        dataset.datasetId,
      ].any((s) => s.isEmpty || s.length > 512)) {
    throw const FormatException('Unreadable Reports preview scope');
  }
  return Uri(
    scheme: 'https',
    host: 'reports.asodya.com',
    pathSegments: [
      'v1',
      'menu',
      dataset.project,
      dataset.report,
      dataset.datasetId,
    ],
    queryParameters: reportsPreviewQuery(
      language: language,
      theme: theme,
      filters: filters,
    ),
  );
}

/// The public descriptor endpoint enforces anonymous embeddability. Its HTML
/// is never consumed; only exact official scope URLs are accepted.
Uri validatedPublicReportsEmbedUri(
  Map<String, dynamic> value,
  ReportDatasetPickerItem dataset, {
  required Map<String, String> query,
}) {
  Uri checked(Object? raw, String view) {
    if (raw is! String) {
      throw const FormatException('Missing Reports preview URL');
    }
    final uri = Uri.tryParse(raw),
        parts = [
          'v1',
          view,
          dataset.project,
          dataset.report,
          dataset.datasetId,
        ];
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'reports.asodya.com' ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        uri.fragment.isNotEmpty ||
        uri.pathSegments.length != parts.length ||
        List.generate(
          parts.length,
          (i) => uri.pathSegments[i] != parts[i],
        ).contains(true) ||
        uri.queryParametersAll.length != query.length ||
        query.entries.any(
          (e) =>
              uri.queryParametersAll[e.key]?.length != 1 ||
              uri.queryParameters[e.key] != e.value,
        )) {
      throw const FormatException('Reports preview scope changed');
    }
    return uri;
  }

  if (value['title'] is! String ||
      value['width'] is! int ||
      value['height'] is! int ||
      value['width'] < 1 ||
      value['height'] < 1 ||
      value['width'] > 4096 ||
      value['height'] > 4096) {
    throw const FormatException('Invalid public Reports descriptor');
  }
  checked(value['source_url'], 'menu');
  return checked(value['embed_url'], 'embed');
}
