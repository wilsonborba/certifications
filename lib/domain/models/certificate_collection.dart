import 'package:certifications/domain/models/certificate_verification.dart';

class CertificateCollectionPage {
  const CertificateCollectionPage({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });
  final List<IssuedCertificate> items;
  final int total, limit, offset;
  factory CertificateCollectionPage.fromJson(Map<String, dynamic> json) {
    if (json['items'] is! List ||
        json['total'] is! int ||
        json['limit'] is! int ||
        json['offset'] is! int) {
      throw const FormatException('Invalid certificate collection page');
    }
    return CertificateCollectionPage(
      items: (json['items'] as List)
          .map(
            (v) =>
                IssuedCertificate.fromJson((v as Map).cast<String, dynamic>()),
          )
          .toList(growable: false),
      total: json['total'] as int,
      limit: json['limit'] as int,
      offset: json['offset'] as int,
    );
  }
}
