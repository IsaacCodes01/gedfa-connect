import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Gets the photo of the signed team sheet ready (4b3): the right way up,
/// at most 1600 px on its long side, and small enough (600 KB) for the
/// phone to keep while there is no signal. Signatures stay readable.
///
/// Returns null if the file isn't an image we can read.
Uint8List? makeSheetPhoto(Uint8List source) {
  final decoded = img.decodeImage(source);
  if (decoded == null) return null;
  var photo = img.bakeOrientation(decoded);
  const longest = 1600;
  if (photo.width > longest || photo.height > longest) {
    photo = photo.width >= photo.height
        ? img.copyResize(
            photo,
            width: longest,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            photo,
            height: longest,
            interpolation: img.Interpolation.average,
          );
  }
  late Uint8List jpg;
  for (final quality in const [78, 62, 45, 30]) {
    jpg = img.encodeJpg(photo, quality: quality);
    if (jpg.length <= 600 * 1024) break;
  }
  return jpg;
}
