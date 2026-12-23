import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// `window.gedfaLine`, set by the start screen in `web/index.html`.
int webStartLine() {
  if (!web.window.hasProperty('gedfaLine'.toJS).toDart) return -1;
  final value = web.window.getProperty<JSAny?>('gedfaLine'.toJS);
  return value.isA<JSNumber>() ? (value as JSNumber).toDartInt : -1;
}
