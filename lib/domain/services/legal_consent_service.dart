import 'dart:convert';

import 'package:certifications/core/settings.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/models/legal_consent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Domain service for the native 3-step onboarding legal gate (`AS3.NATIVE.01`)
/// and post-login sync against `domain_api` (`GET /apps/domain/v1/legal/status`
/// and `POST /apps/domain/v1/legal/accept`).
class LegalConsentService extends ChangeNotifier {
  LegalConsentService({
    LocalSourceAdapter? storage,
    ApiAdapter? apiAdapter,
  }) : _storage =
           storage ??
           LocalSourceAdapter(namespace: 'certifications.legal_consent'),
       _api = apiAdapter ?? ApiAdapter();

  static final LegalConsentService instance = LegalConsentService();

  static const String _storageKey = 'consent_v1';

  final LocalSourceAdapter _storage;
  final ApiAdapter _api;
  LocalLegalConsent? _cached;
  bool _loaded = false;

  /// Returns true on supported native platforms (Android, iOS, Linux, macOS)
  /// and false on web (`AS3.NATIVE.01`).
  static bool isNativePlatform({
    TargetPlatform? platformOverride,
    bool? isWebOverride,
  }) {
    final runningOnWeb = isWebOverride ?? kIsWeb;
    if (runningOnWeb) return false;
    final platform = platformOverride ?? defaultTargetPlatform;
    return platform == TargetPlatform.android ||
        platform == TargetPlatform.iOS ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS;
  }

  /// Cached consent state if already loaded from local storage.
  LocalLegalConsent? get cachedConsent => _cached;

  /// Reads the stored local legal consent record, if present.
  Future<LocalLegalConsent?> readLocalConsent() async {
    if (_loaded) return _cached;
    try {
      final raw = await _storage.read<Map<String, dynamic>>(_storageKey);
      _loaded = true;
      if (raw != null) {
        _cached = LocalLegalConsent.fromJson(raw);
      }
      return _cached;
    } on MissingPluginException {
      _loaded = true;
      return _cached;
    } catch (_) {
      _loaded = true;
      return _cached;
    }
  }

  /// Returns true when both Terms of Service and Privacy Policy have been
  /// accepted on this device.
  Future<bool> hasLocalAcceptance() async {
    final local = await readLocalConsent();
    return local != null && local.isComplete;
  }

  /// Persists pre-login acceptance locally with `synced: false` so it syncs
  /// automatically right after sign-in.
  Future<LocalLegalConsent> recordPreLoginAcceptance({
    bool termsOfService = true,
    bool privacyPolicy = true,
    DateTime? acceptedAt,
  }) async {
    final complete = termsOfService && privacyPolicy;
    final consent = LocalLegalConsent(
      anonAcknowledged: complete,
      termsOfService: termsOfService,
      privacyPolicy: privacyPolicy,
      synced: false,
      acceptedAt: (acceptedAt ?? DateTime.now()).toUtc(),
    );
    await _persist(consent);
    return consent;
  }

  /// Records that an already-authenticated session has satisfied onboarding on
  /// this device so signing out does not re-trigger first-run onboarding.
  Future<void> markSyncedAccepted() async {
    if (_cached != null && _cached!.isComplete && _cached!.synced) return;
    final accepted = LocalLegalConsent(
      anonAcknowledged: true,
      termsOfService: true,
      privacyPolicy: true,
      synced: true,
      acceptedAt: _cached?.acceptedAt ?? DateTime.now().toUtc(),
    );
    _cached = accepted;
    _loaded = true;
    await _persist(accepted);
  }

  /// Synchronizes locally accepted pre-login consent with `domain_api` right
  /// after sign-in (`GET /apps/domain/v1/legal/status` then
  /// `POST /apps/domain/v1/legal/accept` for any unaccepted documents).
  Future<LegalSyncResult> syncAfterSignIn() async {
    final local = await readLocalConsent();
    final remoteStatus = Map<String, LegalDocumentStatus>.from(
      await _fetchRemoteStatus(),
    );
    final syncedDocuments = <String>[];

    if (local != null && !local.synced) {
      for (final documentType in LegalDocumentType.requiredDocuments) {
        final acceptedLocally = local.isDocumentAccepted(documentType);
        final acceptedRemotely = remoteStatus[documentType]?.accepted == true;
        if (acceptedLocally && !acceptedRemotely) {
          final updated = await _acceptRemoteDocument(documentType);
          remoteStatus[documentType] = updated;
          syncedDocuments.add(documentType);
        }
      }
    }

    final pendingDocuments = <String>[
      for (final documentType in LegalDocumentType.requiredDocuments)
        if (remoteStatus[documentType]?.accepted != true) documentType,
    ];

    if (pendingDocuments.isEmpty) {
      final updatedLocal = LocalLegalConsent(
        anonAcknowledged: true,
        termsOfService: true,
        privacyPolicy: true,
        synced: true,
        acceptedAt: local?.acceptedAt ?? DateTime.now().toUtc(),
      );
      await _persist(updatedLocal);
      return LegalSyncResult(
        synced: true,
        wasAlreadySynced: syncedDocuments.isEmpty,
        needsUserAcceptance: false,
        syncedDocuments: List<String>.unmodifiable(syncedDocuments),
        pendingDocuments: const <String>[],
        remoteStatus: Map<String, LegalDocumentStatus>.unmodifiable(
          remoteStatus,
        ),
        localConsent: updatedLocal,
      );
    }

    return LegalSyncResult(
      synced: false,
      wasAlreadySynced: false,
      needsUserAcceptance: true,
      syncedDocuments: List<String>.unmodifiable(syncedDocuments),
      pendingDocuments: List<String>.unmodifiable(pendingDocuments),
      remoteStatus: Map<String, LegalDocumentStatus>.unmodifiable(remoteStatus),
      localConsent: local,
    );
  }

  Future<Map<String, LegalDocumentStatus>> _fetchRemoteStatus() async {
    final response = await _api.get(app_settings.legalStatusUri);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Legal status request failed (${response.statusCode})',
      );
    }
    final decoded = jsonDecode(response.body);
    final data = decoded is Map<String, dynamic> && decoded['data'] != null
        ? decoded['data']
        : decoded;
    final result = <String, LegalDocumentStatus>{};
    if (data is Map<String, dynamic>) {
      final docs = data['documents'] ?? data['statuses'] ?? data;
      if (docs is List) {
        for (final entry in docs) {
          if (entry is Map) {
            final map = Map<String, dynamic>.from(entry);
            final key = (map['document_type'] ?? map['type'] ?? '').toString();
            if (key.isNotEmpty) {
              result[key] = LegalDocumentStatus.fromJson(key, map);
            }
          }
        }
      } else if (docs is Map) {
        for (final entry in docs.entries) {
          final key = entry.key.toString();
          if (entry.value is Map) {
            result[key] = LegalDocumentStatus.fromJson(
              key,
              Map<String, dynamic>.from(entry.value as Map),
            );
          } else if (entry.value is bool) {
            result[key] = LegalDocumentStatus(
              documentType: key,
              accepted: entry.value as bool,
            );
          }
        }
      }
    }
    return result;
  }

  Future<LegalDocumentStatus> _acceptRemoteDocument(String documentType) async {
    final response = await _api.post(
      app_settings.legalAcceptUri,
      body: jsonEncode(<String, dynamic>{'document_type': documentType}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Legal accept request failed (${response.statusCode})',
      );
    }
    final decoded = response.body.trim().isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(response.body);
    final data = decoded is Map<String, dynamic> && decoded['data'] is Map
        ? Map<String, dynamic>.from(decoded['data'] as Map)
        : (decoded is Map<String, dynamic> ? decoded : const <String, dynamic>{});
    return LegalDocumentStatus(
      documentType: documentType,
      accepted: data['accepted'] is bool ? data['accepted'] as bool : true,
      version: data['version']?.toString(),
      acceptedAt: data['accepted_at'] is String
          ? DateTime.tryParse(data['accepted_at'] as String)
          : DateTime.now().toUtc(),
    );
  }

  Future<void> _persist(LocalLegalConsent consent) async {
    _cached = consent;
    _loaded = true;
    try {
      await _storage.upsert(_storageKey, consent.toJson());
    } on MissingPluginException {
      // Headless unit test without path_provider keeps in-memory state.
    } catch (_) {
      // Keep in-memory state if local disk storage is unavailable.
    }
    notifyListeners();
  }

  /// Clears stored local consent state (for testing or device reset).
  Future<void> clearLocalConsent() async {
    _cached = null;
    _loaded = true;
    try {
      await _storage.delete(_storageKey);
    } on MissingPluginException {
      // Ignore in headless tests.
    } catch (_) {
      // Ignore storage errors during reset.
    }
    notifyListeners();
  }
}
