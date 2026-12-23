// S11a (Isaac, 23 Dec 2026): which friendly line the web page's start
// screen showed last, so the app's start-up screen carries on after it.
//
// Same idea as core/utils/open_link.dart: Dart picks ONE of the two files
// below.
// - web_start_line_web.dart on the web: reads window.gedfaLine
// - web_start_line_io.dart in the Android and iPhone apps (no web ball)
import 'web_start_line_io.dart'
    if (dart.library.js_interop) 'web_start_line_web.dart'
    as platform;

/// The index (in `startupLines`) of the last line the web page showed
/// under its ball, or -1 when it showed none (the apps, or a fast load).
int webStartLine() => platform.webStartLine();
