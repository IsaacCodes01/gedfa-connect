import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Web version: an `<img>` element placed in the Flutter screen.
/// `transparent` and `pointer-events: none` let a finger on the page still
/// scroll and double-tap to zoom (the touch goes to Flutter, not to the
/// picture).
Widget webPageImage(String dataUrl) => HtmlElementView.fromTagName(
  // A new src means a new element
  key: ValueKey(dataUrl.hashCode),
  tagName: 'img',
  hitTestBehavior: PlatformViewHitTestBehavior.transparent,
  onElementCreated: (element) {
    final img = element as web.HTMLImageElement;
    img
      ..src = dataUrl
      ..alt = 'Team sheet';
    img.style
      ..width = '100%'
      ..height = '100%'
      ..display = 'block'
      ..setProperty('pointer-events', 'none')
      ..setProperty('user-select', 'none')
      ..setProperty('-webkit-user-select', 'none');
  },
);

/// Web version: the browser's own name tag.
String browserUserAgent() => web.window.navigator.userAgent;

/// Web version: `web/index.html` sets `dartPdfJsBaseUrl` only for the
/// older legacy build; the name says its version too ("legacy 4.10.38").
String pdfJsBuildName() {
  if (!web.window.hasProperty('dartPdfJsBaseUrl'.toJS).toDart) {
    return 'modern';
  }
  final url = web.window.getProperty<JSString>('dartPdfJsBaseUrl'.toJS).toDart;
  final version = RegExp(r'pdfjs-dist@([^/]+)').firstMatch(url)?.group(1);
  return version == null ? 'legacy' : 'legacy $version';
}
