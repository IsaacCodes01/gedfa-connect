import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:gedfa_connect/core/utils/picture_out.dart' show PictureFile;
import 'package:web/web.dart' as web;

web.File _file(PictureFile p) => web.File(
  <JSAny>[p.png.toJS].toJS,
  p.name,
  web.FilePropertyBag(type: 'image/png'),
);

web.ShareData _data(List<PictureFile> pictures) =>
    web.ShareData(files: [for (final p in pictures) _file(p)].toJS);

/// Web version: only when this browser says it can share a PNG file.
bool canSharePictures() {
  final navigator = web.window.navigator;
  if (!navigator.hasProperty('canShare'.toJS).toDart) return false;
  try {
    return navigator.canShare(_data([(png: Uint8List(1), name: 'test.png')]));
  } catch (_) {
    return false;
  }
}

Future<bool> sharePictures(List<PictureFile> pictures, Rect? from) async {
  try {
    await web.window.navigator.share(_data(pictures)).toDart;
    return true;
  } catch (e) {
    // The list was closed without choosing
    if ('$e'.contains('AbortError')) return false;
    rethrow;
  }
}

/// A normal browser download.
Future<bool> savePicture(PictureFile picture) async {
  final url = web.URL.createObjectURL(_file(picture));
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = picture.name;
  web.document.body!.append(link);
  link
    ..click()
    ..remove();
  // Safari still reads it for a moment after the click
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return true;
}
