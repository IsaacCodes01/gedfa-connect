import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Runs before every test file (Flutter finds it by its name). The app's
/// real fonts are loaded from assets/fonts first, never from the internet:
/// so a test measures the words as a phone does, the same on every computer.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await GoogleFonts.pendingFonts([
    GoogleFonts.poppins(fontWeight: FontWeight.w400),
    GoogleFonts.poppins(fontWeight: FontWeight.w500),
    GoogleFonts.poppins(fontWeight: FontWeight.w600),
    GoogleFonts.roboto(fontWeight: FontWeight.w500),
    GoogleFonts.caveat(fontWeight: FontWeight.w600),
  ]);
  await testMain();
}
