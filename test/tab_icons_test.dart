// R-d: the tab icons (Material Symbols Rounded, filled when selected) and the
// gold mark under the selected tab (mockup refresh-light.html, R6).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/app_shell.dart';
import 'package:gedfa_connect/app/theme.dart';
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

  Future<Rect> markAt(WidgetTester tester, int index) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 72,
              child: SelectedTabMark(index: index, count: 5),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester.getRect(find.byKey(const ValueKey('selectedTabMark')));
  }

  testWidgets('the gold mark sits under the middle of the selected tab', (
    tester,
  ) async {
    final first = await markAt(tester, 0);
    expect(first.size, const Size(18, 4));
    // 400 px / 5 tabs = 80 px each: the middle of tab 0 is 40 px from the left
    final left = tester.getTopLeft(find.byType(SelectedTabMark)).dx;
    expect(first.center.dx - left, closeTo(40, 0.5));

    final third = await markAt(tester, 2);
    expect(third.center.dx - left, closeTo(200, 0.5));

    final box = tester.widget<Container>(
      find.byKey(const ValueKey('selectedTabMark')),
    );
    expect((box.decoration! as BoxDecoration).color, AppColors.ghanaGold);
  });
}
