import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class SourcePdfPreview extends StatefulWidget {
  const SourcePdfPreview({super.key, required this.bytes});
  final List<int> bytes;
  @override
  State<SourcePdfPreview> createState() => _SourcePdfPreviewState();
}

class _SourcePdfPreviewState extends State<SourcePdfPreview> {
  static int _nextId = 0;
  late final String _viewType;
  late final String _url;
  @override
  void initState() {
    super.initState();
    _viewType = 'study-source-pdf-${++_nextId}';
    _url = web.URL.createObjectURL(
      web.Blob(
        [Uint8List.fromList(widget.bytes).toJS].toJS,
        web.BlobPropertyBag(type: 'application/pdf'),
      ),
    );
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final frame = web.HTMLIFrameElement()
        ..src = _url
        ..title = 'PDF source preview';
      frame.style
        ..border = '0'
        ..width = '100%'
        ..height = '100%';
      return frame;
    });
  }

  @override
  void dispose() {
    web.URL.revokeObjectURL(_url);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
