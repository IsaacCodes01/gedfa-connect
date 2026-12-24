import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  testWidgets('every font the theme uses is bundled', (tester) async {
    expect(GoogleFonts.config.allowRuntimeFetching, isFalse);
    await tester.runAsync(() async {
      AppTheme.light();
      AppTheme.dark();
      // Throws when a font isn't in assets/fonts
      await GoogleFonts.pendingFonts();
    });
  });

  test('the app never downloads a font', () {
    expect(
      File('lib/main.dart').readAsStringSync(),
      contains('GoogleFonts.config.allowRuntimeFetching = false;'),
    );
  });
}
