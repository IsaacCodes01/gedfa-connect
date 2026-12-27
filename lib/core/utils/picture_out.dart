// A PNG picture out of the app: shared with the phone's own list (WhatsApp,
// Instagram, email) or saved as a file (HT8).
//
// Same idea as open_link.dart: Dart picks ONE of the two files below.
// - picture_out_web.dart on the web: the browser's own share and download
// - picture_out_io.dart in the Android and iPhone apps
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'picture_out_io.dart'
    if (dart.library.js_interop) 'picture_out_web.dart'
    as platform;

/// One finished picture and its file name.
typedef PictureFile = ({Uint8List png, String name});

class PictureOut {
  const PictureOut();

  /// Can this phone or browser share a picture? Many laptop browsers can't.
  bool get canShare => platform.canSharePictures();

  /// All of them at once. False when the person closed the list without
  /// choosing.
  ///
  /// Call this DIRECTLY in a button's onPressed with the pictures ready: a
  /// browser refuses to share when it isn't right after a tap. [from] =
  /// where the button is (an iPad points its list at it).
  Future<bool> share(List<PictureFile> pictures, {Rect? from}) =>
      platform.sharePictures(pictures, from);

  /// False when the person closed the "Save to" window.
  Future<bool> save(PictureFile picture) => platform.savePicture(picture);
}

/// Tests put their own here.
final pictureOutProvider = Provider<PictureOut>((ref) => const PictureOut());
