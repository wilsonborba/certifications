import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class SourcePdfPreview extends StatelessWidget {
  const SourcePdfPreview({super.key, required this.bytes});
  final List<int> bytes;
  @override
  Widget build(BuildContext context) =>
      SfPdfViewer.memory(Uint8List.fromList(bytes));
}
