// The team sheet's page as a normal web picture, for Safari (3.3d).
//
// Same idea as core/utils/open_link.dart: Dart picks ONE of the two files
// below.
// - web_page_image_web.dart on the web: a real <img> element
// - web_page_image_io.dart in the Android and iPhone apps (never shown there)
import 'package:flutter/widgets.dart';

import 'web_page_image_io.dart'
    if (dart.library.js_interop) 'web_page_image_web.dart'
    as platform;

/// The PDF page picture [dataUrl] (a `data:image/png;base64,…` address) as a
/// normal web `<img>`, not painted by Flutter: in Safari, Flutter leaves a
/// picture this big out and the page stays white (3.3c), but a browser
/// always shows its own pictures. Fills the space it is given.
Widget webPageImage(String dataUrl) => platform.webPageImage(dataUrl);

/// The browser's user agent (its "name tag"), or '' in the apps.
String browserUserAgent() => platform.browserUserAgent();

/// Which pdf.js this browser was given in `web/index.html`: "modern" or
/// "legacy 4.10.38" ('' in the apps). For the clue line when a page comes out
/// blank (3.3e).
String pdfJsBuildName() => platform.pdfJsBuildName();
