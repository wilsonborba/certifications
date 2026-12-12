import 'dart:typed_data';

/// Neutral reference metadata; no author fields, URL or storage locator.
class AttemptVisualReference {
  const AttemptVisualReference({
    required this.id,
    required this.mimeType,
    required this.createdAt,
  });
  final String id;
  final String mimeType;
  final int createdAt;

  static List<AttemptVisualReference> parse(Object? value) {
    if (value == null) return const [];
    if (value is! List || value.length > 64) {
      throw const FormatException('Invalid attempt references');
    }
    return List.unmodifiable(
      value.map((item) {
        if (item is! Map ||
            item['id'] is! String ||
            (item['id'] as String).isEmpty ||
            (item['id'] as String).length > 128 ||
            item['mime_type'] is! String ||
            item['created_at'] is! int) {
          throw const FormatException('Invalid attempt reference');
        }
        return AttemptVisualReference(
          id: item['id'] as String,
          mimeType: item['mime_type'] as String,
          createdAt: item['created_at'] as int,
        );
      }),
    );
  }
}

class AttemptVisualData {
  const AttemptVisualData({
    required this.bytes,
    required this.width,
    required this.height,
  });
  final Uint8List bytes;
  final int width, height;
}
