@TestOn('vm')
library;

import 'dart:convert';

import 'package:certifications/core/utils/app_localizations.dart';
import 'package:certifications/core/utils/my_theme.dart';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/models/legal_consent.dart';
import 'package:certifications/domain/services/legal_consent_service.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:certifications/presentation/components/auth/session_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'design_system_test.dart' show loadFonts;

const _urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');

class _MemoryStorage extends LocalSourceAdapter {
  _MemoryStorage() : super(namespace: 'legal-consent-test');
  final Map<String, dynamic> data = {};

  @override
  Future<T?> read<T>(String key) async => data[key] as T?;

  @override
  Future<void> upsert(String key, dynamic value) async {
    data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    data.remove(key);
  }
}

void main() {
  setUpAll(loadFonts);

  final launches = <String>[];
  setUp(() {
    launches.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_urlLauncherChannel, (call) async {
          if (call.method == 'launch') {
            final args = call.arguments as Map<Object?, Object?>;
            launches.add(args['url'] as String);
            return true;
          }
          return false;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_urlLauncherChannel, null);
  });

  test('isNativePlatform matches AS3.NATIVE.01 platform policy', () {
    expect(
      CertificationsLegalConsentService.isNativePlatform(
        platformOverride: TargetPlatform.android,
        isWebOverride: false,
      ),
      isTrue,
    );
    expect(
      CertificationsLegalConsentService.isNativePlatform(
        platformOverride: TargetPlatform.iOS,
        isWebOverride: false,
      ),
      isTrue,
    );
    expect(
      CertificationsLegalConsentService.isNativePlatform(
        platformOverride: TargetPlatform.linux,
        isWebOverride: false,
      ),
      isTrue,
    );
    expect(
      CertificationsLegalConsentService.isNativePlatform(
        platformOverride: TargetPlatform.macOS,
        isWebOverride: false,
      ),
      isTrue,
    );
    expect(
      CertificationsLegalConsentService.isNativePlatform(
        platformOverride: TargetPlatform.linux,
        isWebOverride: true,
      ),
      isFalse,
    );
  });

  testWidgets(
    'SessionGate enforces 3-step native legal onboarding before sign-in',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.reset);

      final storage = _MemoryStorage();
      final consent = CertificationsLegalConsentService(storage: storage);
      final session = SessionService(
        adapter: ApiAdapter(
          client: MockClient((_) async => http.Response('', 401)),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizationsDelegate(),
            FallbackCupertinoLocalizationsDelegate(),
            FallbackMaterialLocalizationsDelegate(),
            DefaultWidgetsLocalizations.delegate,
            DefaultMaterialLocalizations.delegate,
          ],
          home: SessionGate(
            requestedPath: '/v1/dashboard',
            session: session,
            legalConsentService: consent,
            enforceNativeOnboarding: true,
            authenticatedChild: const Text('Dashboard'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Welcome
      expect(find.byKey(const ValueKey('native-legal-onboarding')), findsOneWidget);
      expect(find.byKey(const ValueKey('onboarding-step-1')), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);
      expect(find.text('Welcome to Certifications'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();

      // Step 2: Privacy and data notice with central policy links.
      expect(find.byKey(const ValueKey('onboarding-step-2')), findsOneWidget);
      expect(find.text('Step 2 of 3'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-open-privacy')));
      await tester.tap(find.byKey(const ValueKey('onboarding-open-consent')));
      await tester.pumpAndSettle();
      expect(launches, [
        'https://asodya.com/privacy-policy',
        'https://asodya.com/consent',
      ]);

      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();

      // Step 3: Mandatory Terms + Privacy checkboxes gate Accept and continue.
      expect(find.byKey(const ValueKey('onboarding-step-3')), findsOneWidget);
      expect(find.text('Step 3 of 3'), findsOneWidget);

      // Tapping accept before both boxes are checked keeps onboarding open.
      await tester.tap(find.byKey(const ValueKey('onboarding-accept')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('onboarding-step-3')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding-terms-checkbox')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-accept')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('onboarding-step-3')), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('onboarding-privacy-checkbox')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('onboarding-accept')));
      await tester.pumpAndSettle();

      // Local consent persisted with synced: false and sign-in card is shown.
      final local = await consent.readLocalConsent();
      expect(local, isNotNull);
      expect(local!.isComplete, isTrue);
      expect(local.synced, isFalse);
      expect(find.byKey(const ValueKey('native-legal-onboarding')), findsNothing);
      expect(find.text('Log in'), findsOneWidget);
    },
  );

  test(
    'syncAfterSignIn calls GET legal/status then POST legal/accept and marks synced',
    () async {
      final storage = _MemoryStorage();
      final requests = <String>[];
      final postedDocs = <String>[];

      final consent = CertificationsLegalConsentService(
        storage: storage,
        apiAdapter: ApiAdapter(
          client: MockClient((request) async {
            requests.add('${request.method} ${request.url.path}');
            if (request.method == 'GET' &&
                request.url.path == '/apps/domain/v1/legal/status') {
              return http.Response(
                jsonEncode({
                  'data': {
                    'documents': [
                      {
                        'document_type': LegalDocumentType.termsOfService,
                        'accepted': false,
                      },
                      {
                        'document_type': LegalDocumentType.privacyPolicy,
                        'accepted': false,
                      },
                    ],
                  },
                }),
                200,
              );
            }
            if (request.method == 'POST' &&
                request.url.path == '/apps/domain/v1/legal/accept') {
              final body = jsonDecode(request.body) as Map<String, dynamic>;
              postedDocs.add(body['document_type'] as String);
              return http.Response(
                jsonEncode({
                  'data': {
                    'document_type': body['document_type'],
                    'accepted': true,
                    'version': '2026-10',
                  },
                }),
                200,
              );
            }
            return http.Response('not found', 404);
          }),
        ),
      );

      await consent.recordPreLoginAcceptance();
      final result = await consent.syncAfterSignIn();

      expect(result.synced, isTrue);
      expect(result.wasAlreadySynced, isFalse);
      expect(result.needsUserAcceptance, isFalse);
      expect(result.syncedDocuments, [
        LegalDocumentType.termsOfService,
        LegalDocumentType.privacyPolicy,
      ]);
      expect(postedDocs, [
        LegalDocumentType.termsOfService,
        LegalDocumentType.privacyPolicy,
      ]);
      expect(requests, [
        'GET /apps/domain/v1/legal/status',
        'POST /apps/domain/v1/legal/accept',
        'POST /apps/domain/v1/legal/accept',
      ]);

      final stored = await consent.readLocalConsent();
      expect(stored?.synced, isTrue);
    },
  );
}
