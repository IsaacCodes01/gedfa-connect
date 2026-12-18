// R-e: UI colours live in the theme (`AppColors` / `AccentTone`), so a later
// refresh changes one file. Real-world colours stay where they are: kits,
// team colours, referee shirts and the printed sheet.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Files allowed to type colours: the theme itself and real-world colours.
const _allowed = {
  'lib/app/theme.dart',
  'lib/core/constants/kit_colors.dart',
  'lib/features/teams/domain/team_colours.dart',
  'lib/features/teams/presentation/steps/colours_step.dart',
  'lib/features/officials/domain/match_officials.dart',
  'lib/features/team_sheets/presentation/official_sheet_pdf.dart',
};

/// One-off colours still typed in screens after R-e1. R-e2 moves them into
/// the theme and lowers this to 0. Never raise it: add a token instead.
const _oneOffsLeft = 50;

void main() {
  test('screens use theme colours, not typed ones (R-e)', () {
    final typed = RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)');
    final found = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      if (_allowed.contains(path)) continue;
      for (final m in typed.allMatches(f.readAsStringSync())) {
        found.add('$path: ${m.group(0)}');
      }
    }
    expect(
      found.length,
      lessThanOrEqualTo(_oneOffsLeft),
      reason: 'Put new colours in AppColors (lib/app/theme.dart):\n'
          '${found.join('\n')}',
    );
  });
}
