import 'package:http/http.dart' as http;
import 'package:certifications/domain/services/native_auth_service.dart';

class NativeSessionClient extends http.BaseClient {
  NativeSessionClient({http.Client? inner}) : _inner = inner ?? http.Client();
  final http.Client _inner;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(NativeAuthService.instance.headers(request.url));
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
