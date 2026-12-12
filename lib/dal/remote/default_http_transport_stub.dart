import 'package:http/http.dart' as http;
import 'native_session_client.dart';
import 'package:certifications/domain/services/native_auth_service.dart';

http.Client createDefaultHttpClient() => NativeSessionClient();
String? readDefaultCsrfToken() => NativeAuthService.instance.cookie('csrf');
