import 'dart:convert';
import 'package:certifications/core/settings.dart';
import 'package:certifications/dal/remote/api_adapter.dart';

class CatalogException implements Exception {
  const CatalogException(this.statusCode);
  final int statusCode;
}

class PublicCatalogService {
  PublicCatalogService({ApiAdapter? adapter})
    : _adapter = adapter ?? ApiAdapter();
  final ApiAdapter _adapter;
  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> query,
  ) async {
    final response = await _adapter.get(
      Uri.parse(
        '${app_settings.ASODYA_API_URL}/apps/certifications/v1$path',
      ).replace(queryParameters: query.isEmpty ? null : query),
    );
    if (response.statusCode != 200) throw CatalogException(response.statusCode);
    final value = jsonDecode(response.body);
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid catalog response');
    }
    return value;
  }

  Future<Map<String, dynamic>> list({String q = '', int offset = 0}) =>
      _get('/catalog', {
        if (q.trim().isNotEmpty) 'q': q.trim(),
        'limit': '20',
        'offset': '$offset',
      });
  Future<Map<String, dynamic>> quiz(String id) =>
      _get('/quizzes/${Uri.encodeComponent(id)}', {});
}
