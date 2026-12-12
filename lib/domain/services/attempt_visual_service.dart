import 'dart:typed_data';
import 'package:certifications/core/settings.dart';
import 'package:certifications/dal/remote/api_adapter.dart';
import 'package:certifications/domain/models/attempt_visual.dart';

class AttemptVisualException implements Exception {
  const AttemptVisualException(this.statusCode);
  final int statusCode;
}

/// Uses only the owner's immutable attempt question version. No author reads.
class AttemptVisualService {
  AttemptVisualService({ApiAdapter? adapter})
    : _adapter = adapter ?? ApiAdapter();
  final ApiAdapter _adapter;
  static const maxBytes = 4 * 1024 * 1024;
  static const maxDimension = 4096;

  Future<AttemptVisualData> load({
    required String attemptId,
    required String questionVersionId,
    required AttemptVisualReference visual,
    Future<void>? cancel,
  }) async {
    if (attemptId.isEmpty ||
        questionVersionId.isEmpty ||
        visual.id.isEmpty ||
        visual.mimeType != 'image/png') {
      throw const FormatException('Invalid reference identity');
    }
    final response = await _adapter.getBoundedBytes(
      Uri.parse(
        '${app_settings.ASODYA_API_URL}/apps/certifications/v1/attempts/${Uri.encodeComponent(attemptId)}/question_versions/${Uri.encodeComponent(questionVersionId)}/visuals/${Uri.encodeComponent(visual.id)}',
      ),
      maxBytes: maxBytes,
      timeout: const Duration(seconds: 30),
      headers: const {'Accept': 'image/png'},
      cancel: cancel,
    );
    if (response.statusCode != 200) {
      throw AttemptVisualException(response.statusCode);
    }
    if (response.headers['content-type']
            ?.split(';')
            .first
            .trim()
            .toLowerCase() !=
        'image/png') {
      throw const FormatException('Reference is not PNG');
    }
    final bytes = response.bodyBytes;
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < 33 ||
        bytes.length > maxBytes ||
        List.generate(8, (i) => bytes[i] == signature[i]).contains(false)) {
      throw const FormatException('Invalid reference PNG');
    }
    final header = ByteData.sublistView(bytes);
    if (header.getUint32(8) != 13 || header.getUint32(12) != 0x49484452) {
      throw const FormatException('Invalid reference PNG header');
    }
    final width = header.getUint32(16), height = header.getUint32(20);
    if (width < 1 ||
        height < 1 ||
        width > maxDimension ||
        height > maxDimension) {
      throw const FormatException('Invalid reference dimensions');
    }
    return AttemptVisualData(bytes: bytes, width: width, height: height);
  }

  void close() => _adapter.close();
}
