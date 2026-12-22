import 'package:flutter/widgets.dart';

/// App version: the apps preview with the phone's own PDF tools, so this is
/// never shown; an empty box keeps the build safe.
Widget webPageImage(String dataUrl) => const SizedBox.shrink();

/// App version: no browser.
String browserUserAgent() => '';

/// App version: no pdf.js.
String pdfJsBuildName() => '';
