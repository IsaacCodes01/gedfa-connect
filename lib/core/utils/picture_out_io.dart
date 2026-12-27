import 'dart:ui' show Rect;

import 'package:file_picker/file_picker.dart';
import 'package:gedfa_connect/core/utils/picture_out.dart' show PictureFile;
import 'package:share_plus/share_plus.dart';

/// App version: every phone has a share list.
bool canSharePictures() => true;

Future<bool> sharePictures(List<PictureFile> pictures, Rect? from) async {
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [
        for (final p in pictures)
          XFile.fromData(p.png, mimeType: 'image/png', name: p.name),
      ],
      // Without this Android gives the picture a name of its own
      fileNameOverrides: [for (final p in pictures) p.name],
      sharePositionOrigin: from,
    ),
  );
  return result.status != ShareResultStatus.dismissed;
}

/// The phone asks where to keep it.
Future<bool> savePicture(PictureFile picture) async =>
    await FilePicker.saveFile(
      fileName: picture.name,
      bytes: picture.png,
      mimeType: 'image/png',
    ) !=
    null;
