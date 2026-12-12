import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/services/session_service.dart';

String? readCsrfToken() => readCookie('csrf');

/// Checks the existing gateway session, including revocation and expiry.
Future<bool> isThereSession({String cookieName = 'csrf'}) async {
  return await SessionService.instance.refresh() == SessionStatus.authenticated;
}
