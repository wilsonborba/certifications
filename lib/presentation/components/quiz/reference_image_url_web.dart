import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// The URL wraps already authenticated, bounded and validated PNG bytes.
/// It never accepts or redirects to an external image URL.
String createReferenceImageUrl(Uint8List bytes) => web.URL.createObjectURL(
  web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'image/png')),
);
void revokeReferenceImageUrl(String url) => web.URL.revokeObjectURL(url);
