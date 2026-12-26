// R-d: the tab icons (Material Symbols Rounded, filled when selected; mockup
// refresh-light.html, R6). The selected tab's pill: selected_tab_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/app_shell.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

void main() {
  test('every role has the icons agreed in R6', () {
    Map<String, IconData> icons(List<ShellDestination> d) => {
      for (final x in d) x.label: x.icon,
    };

    expect(icons(teamDestinations), {
      'Home': Symbols.home_rounded,
      'Squad': Symbols.groups_3_rounded,
      'Fixtures': AppIcons.fixtures, // MT-a: Isaac's calendar.png
      'Profiles': AppIcons.profiles, // MT-a2: resume.png
      'More': Symbols.grid_view_rounded,
    });
    expect(icons(adminDestinations), {
      'Home': Symbols.home_rounded,
      'Teams': AppIcons.teamCrest, // MT-a: football-club.png
      'Players': AppIcons.players, // MT-a: passing.png
      'Fixtures': AppIcons.fixtures,
      'More': Symbols.grid_view_rounded,
    });
    expect(icons(refereeDestinations), {
      'Home': Symbols.home_rounded,
      'Matches': Symbols.sports_rounded,
      'More': Symbols.grid_view_rounded,
    });
  });

  testWidgets('a selected tab icon is filled and bolder', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            TabIcon(Symbols.home_rounded, selected: true, key: Key('on')),
            TabIcon(Symbols.home_rounded, selected: false, key: Key('off')),
          ],
        ),
      ),
    );
    Icon iconIn(String key) => tester.widget<Icon>(
      find.descendant(of: find.byKey(Key(key)), matching: find.byType(Icon)),
    );
    expect(iconIn('on').fill, 1);
    expect(iconIn('on').weight, 500);
    expect(iconIn('off').fill, 0);
    expect(iconIn('off').weight, 400);
  });
}
