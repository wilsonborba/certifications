import 'dart:convert';
import 'package:certifications/core/settings.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/models/certificate_collection.dart';
export 'package:certifications/domain/models/certificate_collection.dart';

class CertificateCollectionException implements Exception {
  const CertificateCollectionException(this.statusCode);
  final int statusCode;
}

class CertificateCollectionApiService {
  CertificateCollectionApiService({ApiAdapter? adapter})
    : _adapter = adapter ?? ApiAdapter();
  final ApiAdapter _adapter;
  Future<CertificateCollectionPage> list({
    int limit = 20,
    int offset = 0,
  }) async {
    final response = await _adapter.get(
      Uri.parse(
        '${app_settings.ASODYA_API_URL}/apps/certifications/v1/me/certificates',
      ),
      queryParams: {'limit': limit, 'offset': offset},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CertificateCollectionException(response.statusCode);
    }
    return CertificateCollectionPage.fromJson(
      (jsonDecode(response.body) as Map).cast<String, dynamic>(),
    );
  }
}
