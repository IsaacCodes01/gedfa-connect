import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:web/web.dart' as web;

web.File _file(Uint8List png, String name) => web.File(
  <JSAny>[png.toJS].toJS,
  name,
  web.FilePropertyBag(type: 'image/png'),
);

web.ShareData _data(Uint8List png, String name) =>
    web.ShareData(files: [_file(png, name)].toJS);

/// Web version: only when this browser says it can share a PNG file.
bool canSharePictures() {
  final navigator = web.window.navigator;
  if (!navigator.hasProperty('canShare'.toJS).toDart) return false;
  try {
    return navigator.canShare(_data(Uint8List(1), 'test.png'));
  } catch (_) {
    return false;
  }
}

Future<bool> sharePicture(Uint8List png, String name, Rect? from) async {
  try {
    await web.window.navigator.share(_data(png, name)).toDart;
    return true;
  } catch (e) {
    // The list was closed without choosing
    if ('$e'.contains('AbortError')) return false;
    rethrow;
  }
}

/// A normal browser download.
Future<bool> savePicture(Uint8List png, String name) async {
  final url = web.URL.createObjectURL(_file(png, name));
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body!.append(link);
  link
    ..click()
    ..remove();
  // Safari still reads it for a moment after the click
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return true;
}
