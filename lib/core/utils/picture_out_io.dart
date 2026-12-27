import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

/// App version: every phone has a share list.
bool canSharePictures() => true;

Future<bool> sharePicture(Uint8List png, String name, Rect? from) async {
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(png, mimeType: 'image/png', name: name)],
      // Without this Android gives the picture a name of its own
      fileNameOverrides: [name],
      sharePositionOrigin: from,
    ),
  );
  return result.status != ShareResultStatus.dismissed;
}

/// The phone asks where to keep it.
Future<bool> savePicture(Uint8List png, String name) async =>
    await FilePicker.saveFile(
      fileName: name,
      bytes: png,
      mimeType: 'image/png',
    ) !=
    null;
