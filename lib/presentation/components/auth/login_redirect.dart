import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/core/routes.dart';
import 'package:certifications/core/utils/my_router_parser.dart';
import 'package:certifications/domain/services/pending_intent_store.dart';
import 'package:certifications/core/settings.dart';
import 'package:certifications/core/utils/my_encryption.dart';
import 'package:certifications/core/utils/my_logs.dart';
import 'package:certifications/presentation/components/auth/auth_artifact_params.dart';

MyEncryption encryptor = MyEncryption();

Future<String> urlRedirectionToAuth({
  bool isToLogin = true,
  String? returnTo,
}) async {
  if (returnTo != null) {
    await PendingIntentStore.instance.saveReturnPath(returnTo);
  }
  final requestedLocation = Uri.tryParse(getLocationHref());
  if (returnTo == null && requestedLocation != null) {
    await PendingIntentStore.instance.saveReturnPath(
      Uri(
        path: requestedLocation.path,
        query: requestedLocation.hasQuery ? requestedLocation.query : null,
      ).toString(),
    );
  }
  if (!kIsWeb) return NativeAuthService.instance.loginUrl();
  // Preserve an Annotations handoff across the external authentication flow.
  final location = Uri.tryParse(getLocationHref());
  if (location != null) {
    final route = CertificationsRoute.parse(location);
    final studyId = switch (route.screen) {
      CertificationsScreen.studyNew => route.preparedStudyId,
      CertificationsScreen.studyDetail => route.id,
      _ => null,
    };
    if (studyId != null) {
      await PendingIntentStore.instance.savePreparedStudyIntent(studyId);
    }
  }
  debug('Redirecting to login...');

  final appContextJson = jsonEncode(app_settings.applicationInfo);

  final encryptedAppContext = await encryptor.encryptPayload(appContextJson);
  if (encryptedAppContext == null || encryptedAppContext.isEmpty) {
    throw Exception('The application context could not be encrypted.');
  }

  final base = Uri.parse(
    isToLogin
        ? app_settings.ASODYA_AUTH_LOGIN_URL
        : app_settings.ASODYA_AUTH_SIGNUP_URL,
  );

  final queryParams = {
    ...buildAppContextQueryParameters(
      encryptedAppContext,
      baseQueryParameters: base.queryParameters,
    ),
    if (returnTo != null && returnTo.isNotEmpty) 'return_to': returnTo,
  };

  final url = base.replace(queryParameters: queryParams).toString();

  return url;
}
