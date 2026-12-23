import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/list_dropdowns.dart';
import 'package:gedfa_connect/features/officials/domain/referee_matches.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/referee_matches_widgets.dart';

/// S11f: the "Coming up" menu looks like the Matchday one: the same width,
/// the same line height, and nothing cut by the count.
void main() {
  Future<void> open(WidgetTester tester, Widget dropdowns, String pill) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(14), child: dropdowns),
        ),
      ),
    );
    await tester.tap(find.byKey(ValueKey(pill)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  // The menu's panel: the surface with the menus' elevation (10)
  Rect menuOf(WidgetTester tester, String lineKey) => tester.getRect(
    find
        .ancestor(
          of: find.byKey(ValueKey(lineKey)),
          matching: find.byWidgetPredicate(
            (w) => w is Material && w.elevation == 10,
          ),
        )
        .first,
  );

  final fixtures = FixtureListDropdowns(
    list: FixtureList.coming,
    counts: const {
      FixtureList.coming: 12,
      FixtureList.results: 24,
      FixtureList.off: 3,
    },
    onList: (_) {},
    round: null,
    onRound: (_) {},
    matchdays: const [
      MatchdayChoice(
        round: 4,
        dates: 'Sat 9 – Sun 10 Jan',
        state: MatchdayState.next,
      ),
    ],
  );

  testWidgets('both Fixtures menus are 260 wide, with the same lines', (
    tester,
  ) async {
    await open(tester, fixtures, 'listPill');
    final list = menuOf(tester, 'list-coming');
    expect(list.width, dropdownMenuWidth);
    final listLine = tester.getRect(find.byKey(const ValueKey('list-coming')));
    // The counts sit inside the menu, none cut at its edge
    for (final n in ['12', '24', '3']) {
      final badge = tester.getRect(find.text(n).last);
      expect(badge.right, lessThan(list.right));
      expect(badge.right, lessThanOrEqualTo(360));
    }
    // "Postponed and cancelled" wraps inside its line, under no count
    final off = tester.getRect(find.text('Postponed and cancelled'));
    expect(off.right, lessThan(tester.getRect(find.text('3').last).left));

    await tester.tapAt(const Offset(180, 600)); // close
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('matchdayPill')));
    await tester.pumpAndSettle();
    expect(menuOf(tester, 'matchday-all').width, dropdownMenuWidth);
    // Every line is at least the same 52 high (the test font is wider
    // than Poppins, so some wrap here)
    expect(listLine.height, greaterThanOrEqualTo(52));
    expect(
      tester.getRect(find.byKey(const ValueKey('matchday-all'))).height,
      greaterThanOrEqualTo(52),
    );
  });

  testWidgets("the referee's menus have the same look", (tester) async {
    await open(
      tester,
      RefereeListDropdowns(
        matches: const RefereeMatches(upcoming: [], played: []),
        list: RefereeList.coming,
        onList: (_) {},
        filter: const RefereeFilter(),
        onFilter: (_) {},
      ),
      'refListPill',
    );
    expect(menuOf(tester, 'refList-coming').width, dropdownMenuWidth);
    expect(
      tester.getRect(find.byKey(const ValueKey('refList-coming'))).height,
      greaterThanOrEqualTo(52),
    );
  });
}
