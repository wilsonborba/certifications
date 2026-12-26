import 'package:flutter/foundation.dart';

/// Required legal document identifiers served by `domain_api` (`ASB.2`).
abstract final class LegalDocumentType {
  static const String termsOfService = 'terms_of_service';
  static const String privacyPolicy = 'privacy_policy';

  static const List<String> requiredDocuments = <String>[
    termsOfService,
    privacyPolicy,
  ];
}

/// Local on-device pre-login legal consent record (`AS3.NATIVE.01`).
@immutable
class LocalLegalConsent {
  const LocalLegalConsent({
    required this.anonAcknowledged,
    required this.termsOfService,
    required this.privacyPolicy,
    required this.synced,
    this.acceptedAt,
  });

  final bool anonAcknowledged;
  final bool termsOfService;
  final bool privacyPolicy;
  final bool synced;
  final DateTime? acceptedAt;

  /// True when both Terms of Service and Privacy Policy are accepted locally.
  bool get isComplete => termsOfService && privacyPolicy;

  /// True when local acceptance must still be posted after sign-in.
  bool get needsRemoteSync => isComplete && !synced;

  bool isDocumentAccepted(String documentType) => switch (documentType) {
    LegalDocumentType.termsOfService => termsOfService,
    LegalDocumentType.privacyPolicy => privacyPolicy,
    _ => false,
  };

  LocalLegalConsent copyWith({
    bool? anonAcknowledged,
    bool? termsOfService,
    bool? privacyPolicy,
    bool? synced,
    DateTime? acceptedAt,
  }) => LocalLegalConsent(
    anonAcknowledged: anonAcknowledged ?? this.anonAcknowledged,
    termsOfService: termsOfService ?? this.termsOfService,
    privacyPolicy: privacyPolicy ?? this.privacyPolicy,
    synced: synced ?? this.synced,
    acceptedAt: acceptedAt ?? this.acceptedAt,
  );

  factory LocalLegalConsent.fromJson(Map<String, dynamic> json) {
    final rawAcceptedAt = json['accepted_at'];
    final parsedAcceptedAt =
        rawAcceptedAt is String && rawAcceptedAt.trim().isNotEmpty
        ? DateTime.tryParse(rawAcceptedAt.trim())
        : null;
    final terms = json['terms_of_service'] == true;
    final privacy = json['privacy_policy'] == true;
    final anon = json['anon_acknowledged'] == true || (terms && privacy);
    return LocalLegalConsent(
      anonAcknowledged: anon,
      termsOfService: terms,
      privacyPolicy: privacy,
      synced: json['synced'] == true,
      acceptedAt: parsedAcceptedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'anon_acknowledged': anonAcknowledged,
    'terms_of_service': termsOfService,
    'privacy_policy': privacyPolicy,
    'synced': synced,
    if (acceptedAt != null) 'accepted_at': acceptedAt!.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LocalLegalConsent &&
        other.anonAcknowledged == anonAcknowledged &&
        other.termsOfService == termsOfService &&
        other.privacyPolicy == privacyPolicy &&
        other.synced == synced &&
        other.acceptedAt == acceptedAt;
  }

  @override
  int get hashCode => Object.hash(
    anonAcknowledged,
    termsOfService,
    privacyPolicy,
    synced,
    acceptedAt,
  );
}

/// Remote status of one legal document returned by `domain_api`.
@immutable
class LegalDocumentStatus {
  const LegalDocumentStatus({
    required this.documentType,
    required this.accepted,
    this.version,
    this.acceptedAt,
  });

  final String documentType;
  final bool accepted;
  final String? version;
  final DateTime? acceptedAt;

  factory LegalDocumentStatus.fromJson(
    String fallbackType,
    Map<String, dynamic> json,
  ) {
    final rawType = json['document_type'] ?? json['type'] ?? fallbackType;
    final rawAt = json['accepted_at'];
    return LegalDocumentStatus(
      documentType: rawType is String && rawType.trim().isNotEmpty
          ? rawType.trim()
          : fallbackType,
      accepted: json['accepted'] == true,
      version: json['version']?.toString(),
      acceptedAt: rawAt is String ? DateTime.tryParse(rawAt) : null,
    );
  }
}

/// Result of syncing pre-login consent with `domain_api` after sign-in.
@immutable
class LegalSyncResult {
  const LegalSyncResult({
    required this.synced,
    required this.wasAlreadySynced,
    required this.needsUserAcceptance,
    required this.syncedDocuments,
    required this.pendingDocuments,
    required this.remoteStatus,
    this.localConsent,
  });

  final bool synced;
  final bool wasAlreadySynced;
  final bool needsUserAcceptance;
  final List<String> syncedDocuments;
  final List<String> pendingDocuments;
  final Map<String, LegalDocumentStatus> remoteStatus;
  final LocalLegalConsent? localConsent;

  bool get isFullyAccepted => pendingDocuments.isEmpty;
}
