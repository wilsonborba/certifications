import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

Future<void> saveDownload(
  List<int> bytes,
  String name,
  String contentType,
) async {
  await FilePicker.platform.saveFile(
    fileName: name,
    bytes: Uint8List.fromList(bytes),
  );
}
