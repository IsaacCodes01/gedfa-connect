// MT-d (mockup MT4, MT4e): the FA's Fixtures tab in the new look. The
// season card (and on a match day the Today card beside it), matchday
// headings with an Officials pill, one card per match, the search.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/core/widgets/swipe_cards.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/fixtures/domain/league_glance.dart';
import 'package:gedfa_connect/features/fixtures/presentation/fa_fixtures_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/match_card.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/result_card.dart';
import 'package:gedfa_connect/features/fixtures/presentation/match_result_screen.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';

FixtureSide _side(String id, String name, String short) => FixtureSide(
  id: id,
  name: name,
  shortName: short,
  colour: const Color(0xFF1259A8),
);

final _ruf = _side('ruf', 'Royal Unique FC', 'RUF');
final _ojr = _side('ojr', 'Ojobi Rangers', 'OJR');
final _ast = _side('ast', 'Asebu Stars', 'AST');
final _mue = _side('mue', 'Mumford Eagles', 'MUE');
final _apy = _side('apy', 'Apam Youth', 'APY');
final _rufB = _side('ruf', 'Royal Unique FC B', 'RUF B');

KitChoice _kit(KitSlot slot) => KitChoice(
  slot: slot,
  kit: const Kit(
    primary: Colors.red,
    shorts: Colors.white,
    socks: Colors.white,
  ),
  raw: const {},
);

/// Saturday 9 Jan 2027, 10 am: a match day.
final _now = DateTime(2027, 1, 9, 10);

Fixture _match(
  String id,
  FixtureSide home,
  FixtureSide away,
  int round,
  DateTime? at, {
  FixtureStatus status = FixtureStatus.scheduled,
  String? note,
  Competition category = Competition.division,
  AgeGroup? group,
}) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: '2026-27_${category.name}-league',
  category: category,
  ageGroup: group,
  round: round,
  home: home,
  away: away,
  kits: MatchKits(
    home: _kit(KitSlot.home),
    away: _kit(KitSlot.away),
    homeGk: _kit(KitSlot.goalkeeper),
    awayGk: _kit(KitSlot.goalkeeper),
  ),
  kickoffAt: at,
  venue: '${home.name.split(' ').first} Park',
  status: status,
  note: note,
);

final _fixtures = [
  _match('a', _ruf, _ojr, 4, DateTime(2027, 1, 9, 15)),
  _match('b', _ast, _mue, 4, DateTime(2027, 1, 9, 15, 30)),
  _match(
    'c',
    _apy,
    _ruf,
    4,
    null,
    status: FixtureStatus.postponed,
    note: 'Waterlogged pitch',
  ),
  _match('d', _ojr, _ast, 5, DateTime(2027, 1, 16, 15)),
  _match('e', _mue, _apy, 3, DateTime(2027, 1, 2, 15)),
  _match(
    'x',
    _ast,
    _apy,
    5,
    DateTime(2027, 1, 17, 15),
    status: FixtureStatus.cancelled,
    note: 'Club withdrew',
  ),
  _match(
    'j',
    _rufB,
    _apy,
    2,
    DateTime(2027, 1, 16, 9),
    category: Competition.juvenile,
    group: AgeGroup.u15,
  ),
];

const _o = AppointedOfficial(uid: 'r', name: 'R');
final _officials = {
  'a': MatchOfficials(
    fixtureId: 'a',
    places: {for (final p in OfficialPlace.values) p: _o},
  ),
  'b': const MatchOfficials(
    fixtureId: 'b',
    places: {OfficialPlace.referee: _o, OfficialPlace.commissioner: _o},
  ),
};

/// Opens the list pill and picks [list] (MT-f).
Future<void> _chooseList(WidgetTester tester, FixtureList list) async {
  await tester.tap(find.byKey(const ValueKey('listPill')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(ValueKey('list-${list.name}')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(360, 2400),
  Brightness brightness = Brightness.light,
  List<Fixture>? fixtures,
  DateTime? now,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
        seasonFixturesProvider.overrideWith(
          (ref) => Stream.value(fixtures ?? _fixtures),
        ),
        seasonOfficialsProvider.overrideWith((ref) => Stream.value(_officials)),
      ],
      child: MaterialApp(
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        home: FaFixturesScreen(now: now ?? _now),
      ),
    ),
  );
  // The Today card's dot breathes for ever: pump, don't settle
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('LeagueGlance', () {
    final division = [
      for (final f in _fixtures)
        if (f.category == Competition.division) f,
    ];

    test('the season card: matches, played, postponed, no referee', () {
      final g = LeagueGlance.of(division, _officials, _now);
      // Postponed and cancelled are left out of "matches"
      expect(g.matches, 4);
      expect(g.played, 1);
      expect(g.postponed, 1);
      // d (Sat 16) has no officials; a and b have a referee
      expect(g.noReferee, 1);
      expect(g.firstNoReferee?.id, 'd');
      expect(g.nextRound, 4);
      expect(g.lastRound, 5);
      expect(g.nextDates, 'Sat 9 Jan');
    });

    test('the Today card: today\'s matches of the next matchday', () {
      final g = LeagueGlance.of(division, _officials, _now);
      expect(g.isMatchDay, isTrue);
      expect([for (final f in g.today) f.id], ['a', 'b']);
      expect(g.todayRound, 4);
      expect(g.todayPostponed, 1);
      expect(g.todayNoReferee, 0);
      expect(g.firstKickoff, DateTime(2027, 1, 9, 15));
    });

    test('no match day: no Today card; all played: no next matchday', () {
      final monday = LeagueGlance.of(
        division,
        _officials,
        DateTime(2027, 1, 11),
      );
      expect(monday.isMatchDay, isFalse);
      expect(monday.nextRound, 5);
      final later = LeagueGlance.of(division, _officials, DateTime(2027, 3, 1));
      expect(later.nextRound, isNull);
      expect(later.nextDates, isNull);
      expect(later.played, 4);
    });

    test('officials: all five set, some, or no referee', () {
      expect(officialsStateOf(_officials['a']), OfficialsState.set);
      expect(officialsStateOf(_officials['b']), OfficialsState.part);
      expect(officialsStateOf(null), OfficialsState.noReferee);
    });

    test('a matchday\'s days', () {
      expect(
        matchdayDates([
          _match('p', _ruf, _ojr, 1, DateTime(2027, 1, 9, 15)),
          _match('q', _ast, _mue, 1, DateTime(2027, 1, 10, 15)),
        ]),
        'Sat 9 – Sun 10 Jan',
      );
    });
  });

  for (final brightness in Brightness.values) {
    for (final width in [360.0, 1280.0]) {
      testWidgets('fits, $width wide, $brightness', (tester) async {
        await _pump(tester, size: Size(width, 2400), brightness: brightness);
        expect(tester.takeException(), isNull);
        expect(find.text('Matchday 4'), findsWidgets);
        await tester.tap(find.text('Juvenile'));
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a match day: the season and Today cards swipe', (tester) async {
    await _pump(tester);
    expect(find.byType(SwipeCards), findsOneWidget);
    expect(find.byKey(const ValueKey('todayCard')), findsOneWidget);
    expect(find.textContaining('Today · Sat 9 Jan · Matchday 4'), findsOne);
    expect(find.textContaining('First kick-off 3:00 pm'), findsOneWidget);
    expect(find.text('to play'), findsOneWidget);
  });

  testWidgets('another day: only the season card', (tester) async {
    await _pump(tester, now: DateTime(2027, 1, 11));
    expect(find.byType(SwipeCards), findsNothing);
    expect(find.byKey(const ValueKey('todayCard')), findsNothing);
    expect(find.textContaining('Matchday 5'), findsWidgets);
    expect(find.text('Next up · Sat 16 – Sun 17 Jan'), findsNothing);
    expect(find.text('Next up · Sat 16 Jan'), findsOneWidget);
  });

  testWidgets('match cards: officials, postponed, cancelled', (tester) async {
    await _pump(tester);
    // Coming up: a, b (today) and d
    expect(find.byType(MatchCard), findsNWidgets(3));
    // S11d: the main referee's name instead of "Officials set" / "2 of 5"
    expect(find.text('Officials set'), findsNothing);
    expect(find.text('2 of 5 officials'), findsNothing);
    expect(find.text('Referee R', findRichText: true), findsNWidgets(2));
    expect(find.byType(RefereeLine), findsNWidgets(3));
    expect(find.text('No referee yet'), findsWidgets);
    // The heading: matchday 4 has one match still to set (b)
    expect(find.text('Officials · 1 to set'), findsWidgets);
    // Postponed and cancelled (MT-f): their own list
    await _chooseList(tester, FixtureList.off);
    expect(find.byType(MatchCard), findsNWidgets(2));
    // Postponed: red edge, TBC, the reason
    expect(find.byKey(const ValueKey('cardEdge-bad')), findsOneWidget);
    expect(find.text('TBC'), findsOneWidget);
    expect(find.text('Waterlogged pitch'), findsOneWidget);
    expect(find.text('Cancelled'), findsWidgets);
    expect(find.text('Make the season'), findsOneWidget);
    expect(find.text('Add a match'), findsOneWidget);
  });

  testWidgets('Juvenile: age pills, the B side, the match length', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Juvenile'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('U13'), findsOneWidget);
    expect(find.text('U17'), findsOneWidget);
    expect(find.text('Royal Unique FC B'), findsOneWidget);
    expect(find.textContaining('U13 players may play up'), findsOneWidget);
    expect(find.text('Juvenile League · U13 · U15 · U17'), findsOneWidget);
    await tester.tap(find.text('U13'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('No matches yet'), findsOneWidget);
  });

  testWidgets('search finds a team\'s matches', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
      find.byKey(const ValueKey('floatingSearchField')),
      'ojo',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MatchCard), findsNWidgets(2));
    expect(
      find.textContaining('2 matches with "ojo"', findRichText: true),
      findsOneWidget,
    );
    // The Today card waits while searching
    expect(find.byType(SwipeCards), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('floatingSearchField')),
      'zzz',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MatchCard), findsNothing);
    expect(find.text('No match'), findsOneWidget);
  });

  testWidgets('no matches: the picture', (tester) async {
    await _pump(tester, fixtures: const []);
    expect(find.byType(EmptyArt), findsOneWidget);
    expect(find.text('No matches yet'), findsOneWidget);
  });

  group('MT-f lists', () {
    test('each match in one list, in the list\'s order', () {
      final division = [
        for (final f in _fixtures)
          if (f.category == Competition.division) f,
      ];
      expect(
        [for (final f in FixtureList.coming.pick(division, _now)) f.id],
        ['a', 'b', 'd'],
      );
      expect(
        [for (final f in FixtureList.results.pick(division, _now)) f.id],
        ['e'],
      );
      expect(
        [for (final f in FixtureList.off.pick(division, _now)) f.id],
        ['c', 'x'],
      );
    });

    test('matchdays: played, next, later', () {
      final division = [
        for (final f in _fixtures)
          if (f.category == Competition.division) f,
      ];
      final days = MatchdayChoice.of(division, _now);
      expect([for (final d in days) d.round], [3, 4, 5]);
      expect(
        [for (final d in days) d.state],
        [MatchdayState.played, MatchdayState.next, MatchdayState.later],
      );
      expect(days[0].dates, 'Sat 2 Jan');
      expect(days[2].dates, 'Sat 16 Jan');
    });
  });

  testWidgets('the list pill: Coming up, Results, Postponed and cancelled', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Coming up'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('listPill')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Postponed and cancelled'), findsOneWidget);
    expect(find.text('Played, newest first'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('list-results')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // Results (MT-g): only e (Sat 2 Jan), as a result card; the green card
    expect(find.byType(ResultCard), findsOneWidget);
    expect(find.byType(MatchCard), findsNothing);
    expect(find.text('Mumford Eagles'), findsOneWidget);
    expect(find.byType(SwipeCards), findsNothing);
    expect(find.text('Division League · results'), findsOneWidget);
    expect(find.text('results to come'), findsOneWidget);
    expect(find.text('Result to come'), findsOneWidget);
    expect(find.text('SAT'), findsOneWidget);
    expect(find.text('JAN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the season card\'s postponed › opens that list', (tester) async {
    await _pump(tester, now: DateTime(2027, 1, 11));
    await tester.tap(find.text('postponed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Waterlogged pitch'), findsOneWidget);
  });

  testWidgets('the matchday pill filters every list', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('matchdayPill')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Sat 2 Jan · played'), findsOneWidget);
    expect(find.text('Sat 9 Jan · next'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('matchday-5')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Matchday 5'), findsWidgets);
    expect(find.text('Show all matchdays'), findsOneWidget);
    // Matchday 5 isn't the next: no season card; only d to come
    expect(find.byType(MatchCard), findsOneWidget);
    // Results of matchday 5: none yet
    await _chooseList(tester, FixtureList.results);
    expect(find.text('No results on this matchday yet'), findsOneWidget);
    // Postponed and cancelled: x (cancelled, matchday 5)
    await _chooseList(tester, FixtureList.off);
    expect(find.text('Club withdrew'), findsOneWidget);
    await tester.tap(find.text('Show all matchdays'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MatchCard), findsNWidgets(2));
    expect(find.text('All matchdays'), findsOneWidget);
  });

  group('MT-g results', () {
    final e = _fixtures.firstWhere((f) => f.id == 'e');

    test('W, D or L for a team; nothing without a score', () {
      // e: Mumford Eagles (home) v Apam Youth
      expect(ResultMark.of(e, 'mue', (home: 2, away: 0)), ResultMark.win);
      expect(ResultMark.of(e, 'apy', (home: 2, away: 0)), ResultMark.loss);
      expect(ResultMark.of(e, 'apy', (home: 1, away: 1)), ResultMark.draw);
      expect(ResultMark.of(e, 'apy', null), isNull);
    });

    Future<void> card(WidgetTester tester, Widget child, Brightness b) =>
        tester.pumpWidget(
          MaterialApp(
            theme: b == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
            home: Scaffold(
              body: Center(child: SizedBox(width: 320, child: child)),
            ),
          ),
        );

    for (final b in Brightness.values) {
      testWidgets('a result card with and without a score, $b', (tester) async {
        await card(tester, ResultCard(fixture: e), b);
        expect(find.text('Result to come'), findsOneWidget);
        expect(find.text('–'), findsNWidgets(2));
        expect(find.text('—'), findsOneWidget);
        // Phase 4: the score, FT for the FA, W / D / L for a team
        await card(
          tester,
          ResultCard(fixture: e, score: (home: 2, away: 0)),
          b,
        );
        expect(find.text('Result to come'), findsNothing);
        expect(find.text('0'), findsOneWidget);
        expect(find.text('FT'), findsOneWidget);
        await card(
          tester,
          ResultCard(fixture: e, teamId: 'apy', score: (home: 2, away: 0)),
          b,
        );
        expect(find.text('L'), findsOneWidget);
        await card(tester, ResultCard(fixture: e, teamId: 'apy'), b);
        expect(find.text('?'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the Match result page: result to come, $b', (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
              fixtureProvider.overrideWith((ref, id) => Stream.value(e)),
            ],
            child: MaterialApp(
              theme: b == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
              home: const MatchResultScreen(fixtureId: 'e', isFa: true),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Match result'), findsOneWidget);
        expect(find.text('Division · Matchday 3'), findsOneWidget);
        expect(find.text('– –'), findsOneWidget);
        expect(find.text('PLAYED'), findsOneWidget);
        expect(find.text('Result to come'), findsOneWidget);
        expect(find.text('1 · Played'), findsOneWidget);
        expect(find.text('3 · Approved'), findsOneWidget);
        expect(find.text('Open match details'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
