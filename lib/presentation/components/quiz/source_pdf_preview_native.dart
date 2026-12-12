import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

class SourcePdfPreview extends StatelessWidget {
  const SourcePdfPreview({super.key, required this.bytes});
  final List<int> bytes;
  @override
  Widget build(BuildContext context) => PdfPreview(
    build: (_) async => Uint8List.fromList(bytes),
    allowPrinting: false,
    allowSharing: false,
    canChangePageFormat: false,
    canChangeOrientation: false,
    canDebug: false,
    useActions: false,
  );
}
