// HT7: Season stats (mockup ht-home-screens.html, Season stats): the
// numbers, full rankings with shared places, the dropdown, the filters, the
// search and the names that load while scrolling.
// To look at the screens: SEASON_STATS_OUT=folder flutter test this file
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/season_stats_card.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/cup.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_leaders.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/season_stats_screen.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _names = {
  'OJO': ('Ojobi Rangers', 0xFF1259A8),
  'RUF': ('Royal Unique FC', 0xFFCE1126),
  'AST': ('Asebu Stars', 0xFF00703F),
  'BDU': ('Buduburam United', 0xFFC2410C),
  'NYE': ('Nyanyano Eagles', 0xFF5B3FC4),
  'FET': ('Gomoa Fetteh FC', 0xFFB3122A),
  'AFR': ('Afransi FC', 0xFF0E7490),
  'POT': ('Potsin United', 0xFF475569),
  'RSF': ('Royal Stars FC', 0xFF17345A),
  'GUS': ('Golden Unity Stars', 0xFF8A6A00),
};
const _first = ['Kofi', 'Yaw', 'Ebo', 'Nana', 'Kojo', 'Ato', 'Fiifi', 'Kwesi'];
const _last = ['Mensah', 'Baah', 'Essel', 'Amoah', 'Donkor', 'Quansah'];

FixtureSide _side(String id) => FixtureSide(
  id: id,
  name: _names[id]!.$1,
  shortName: id,
  colour: Color(_names[id]!.$2),
);

KitChoice _kit(KitSlot slot) => KitChoice(
  slot: slot,
  kit: const Kit(
    primary: Colors.blue,
    shorts: Colors.white,
    socks: Colors.blue,
  ),
  raw: const {},
);

final _now = DateTime(2027, 1, 5, 9);

Fixture _match(
  String id, {
  String home = 'OJO',
  String away = 'RUF',
  AgeGroup? group,
  String competition = '2026-27_division-league',
  MatchResult? result,
  FixtureStatus status = FixtureStatus.scheduled,
  DateTime? at,
}) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: competition,
  category: group == null ? Competition.division : Competition.juvenile,
  ageGroup: group,
  round: 1,
  home: _side(home),
  away: _side(away),
  kits: MatchKits(
    home: _kit(KitSlot.home),
    away: _kit(KitSlot.away),
    homeGk: _kit(KitSlot.goalkeeper),
    awayGk: _kit(KitSlot.goalkeeper),
  ),
  kickoffAt: status == FixtureStatus.postponed
      ? null
      : at ?? DateTime(2026, 12, 12, 15),
  venue: 'Park',
  status: status,
  result: result,
);

/// 'OJO1' to 'OJO11' start (1 in goal), 12 to 14 are on the bench.
ReportSquad _squad(String team) => ReportSquad(
  players: [
    for (var i = 1; i <= 14; i++)
      ReportPlayer(
        id: '$team$i',
        name:
            '${_first[(i + team.codeUnitAt(0)) % 8]} '
            '${_last[(i * 5 + team.codeUnitAt(1)) % 6]}',
        number: i,
        starter: i <= 11,
        goalkeeper: i == 1,
      ),
  ],
  officials: const [
    ReportOfficial(id: 'official-1', name: 'Ato Coach', role: 'Head coach'),
  ],
);

MatchEvent _goal(
  String player, {
  GoalKind kind = GoalKind.open,
  String? assist,
}) => MatchEvent(
  id: 0,
  type: MatchEventType.goal,
  teamId: player.substring(0, 3),
  playerId: player,
  minute: 20,
  goal: kind,
  assistId: assist,
);

MatchEvent _card(
  String team,
  String person, {
  bool red = false,
  String reason = 'Persistent offences',
  int minute = 30,
}) => MatchEvent(
  id: 0,
  type: MatchEventType.card,
  teamId: team,
  playerId: person,
  minute: minute,
  card: red ? CardColour.red : CardColour.yellow,
  reason: reason,
);

/// A match and its approved report, the score worked out from the goals.
(Fixture, MatchReport) _played(
  String id,
  List<MatchEvent> events, {
  String home = 'OJO',
  String away = 'RUF',
  AgeGroup? group,
  String competition = '2026-27_division-league',
  ReportEnd end = const ReportEnd(),
  MatchScore? awarded,
}) {
  final report = MatchReport(
    fixtureId: id,
    homeId: home,
    awayId: away,
    events: [for (final (i, e) in events.indexed) e.withId(i + 1)],
    squads: {home: _squad(home), away: _squad(away)},
    end: end,
  );
  final (h, a) = report.score();
  return (
    _match(
      id,
      home: home,
      away: away,
      group: group,
      competition: competition,
      result: MatchResult(
        score: (home: h, away: a),
        isApproved: true,
        ending: end.ending.name,
        minute: end.minute,
        awarded: awarded == null
            ? null
            : AwardedResult(score: awarded, reason: 'Art. 33'),
      ),
    ),
    report,
  );
}

SeasonStats _stats(
  List<(Fixture, MatchReport)> played, {
  List<Fixture> others = const [],
  StatSide side = StatSide.division,
  StatComp comp = StatComp.all,
}) => SeasonStats.of(
  fixtures: [for (final p in played) p.$1, ...others],
  approved: [for (final p in played) p.$2],
  cups: {'gala1': _gala},
  now: _now,
  side: side,
  comp: comp,
);

final _gala = Cup(
  id: 'gala1',
  season: '2026-27',
  kind: CupKind.gala,
  name: 'Easter Gala',
  who: CupWho.division,
  entries: const [],
  format: CupFormat.knockout,
  legs: 1,
  level: LevelRule.values.first,
  bracketFrom: 0,
  seeded: false,
  stage: CupStage.values.first,
);

/// "1 Kofi Mensah 3"
List<(int, String, int)> _short(List<StatRow> rows) => [
  for (final r in rows) (r.place, r.playerId ?? r.team.id, r.count),
];

/// A whole season like the mockup's: 36 played of 52, 16 to come.
final _season = () {
  final teams = _names.keys.toList();
  final played = <(Fixture, MatchReport)>[];
  var seed = 7;
  int next(int n) => (seed = (seed * 1103515245 + 12345) & 0x7fffffff) ~/ 9 % n;
  for (var i = 0; i < 36; i++) {
    final home = teams[i % 10], away = teams[(i + 1 + i ~/ 10) % 10];
    MatchEvent goal(String t) {
      final kind = GoalKind.values[const [0, 0, 0, 1, 2, 3, 4][next(7)]];
      return _goal(
        '$t${5 + next(7)}',
        kind: kind,
        assist: kind.canHaveAssist && next(3) > 0 ? '$t${2 + next(3)}' : null,
      );
    }

    played.add(
      _played('m$i', home: home, away: away, [
        for (var g = next(4); g > 0; g--) goal(home),
        for (var g = next(3); g > 0; g--) goal(away),
        for (var c = next(3); c > 0; c--)
          _card(
            c.isEven ? home : away,
            '${c.isEven ? home : away}${2 + next(9)}',
            red: next(9) == 0,
            minute: 30 + c,
            reason: const [
              'Persistent offences',
              'Persistent offences',
              'Unsporting behaviour',
              'Dissent by word or action',
              'Delaying the restart',
            ][next(5)],
          ),
        if (i % 9 == 0)
          MatchEvent(
            id: 0,
            type: MatchEventType.miss,
            teamId: home,
            playerId: '${home}9',
            minute: 60,
          ),
      ]),
    );
  }
  return (
    played: played,
    others: [
      for (var i = 0; i < 13; i++) _match('t$i', at: DateTime(2027, 2, i + 1)),
      for (var i = 0; i < 3; i++)
        _match('p$i', status: FixtureStatus.postponed),
      _match('c0', status: FixtureStatus.cancelled),
    ],
  );
}();

// ---------- The screen ----------

Future<GoRouter> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 860),
  Brightness look = Brightness.light,
  double text = 1,
  List<(Fixture, MatchReport)>? played,
  List<Fixture>? others,
  bool refused = false,
  String at = Routes.adminStats,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final reports = played ?? _season.played;
  final router = GoRouter(
    initialLocation: at,
    routes: [
      GoRoute(
        path: Routes.adminHome,
        builder: (_, _) => const Scaffold(body: SeasonStatsCard()),
        routes: [
          GoRoute(path: 'stats', builder: (_, _) => const SeasonStatsScreen()),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        minuteProvider.overrideWithValue(_now),
        seasonFixturesProvider.overrideWith(
          (ref) => Stream.value([
            for (final p in reports) p.$1,
            ...others ?? _season.others,
          ]),
        ),
        approvedReportsProvider.overrideWith(
          (ref) => refused
              ? Stream.error(StateError('permission-denied'))
              : Stream.value([
                  for (final p in reports)
                    SentReport(
                      report: p.$2,
                      status: ReportStatus.approved,
                      refereeName: 'E. Baidoo',
                      signedAt: _now,
                    ),
                ]),
        ),
        seasonCupsProvider.overrideWith((ref) => Stream.value([_gala])),
        allPlayersProvider.overrideWith((ref) => Stream.value([])),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: look == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
        routerConfig: router,
        builder: (context, child) => RepaintBoundary(
          key: const ValueKey('picture'),
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  _noError(tester);
  return router;
}

void _noError(WidgetTester tester) {
  final error = tester.takeException();
  expect(
    error,
    isNull,
    reason: error is FlutterError ? error.toStringDeep() : '$error',
  );
}

Future<void> _picture(WidgetTester tester, String name) async {
  final out = Platform.environment['SEASON_STATS_OUT'];
  if (out == null) return;
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('picture')),
  );
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 1);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _pick(WidgetTester tester, StatCategory c) async {
  await tester.tap(find.byKey(const ValueKey('statDropdown')));
  await tester.pumpAndSettle();
  final line = find.byKey(ValueKey('stat-${c.name}'));
  await tester.ensureVisible(line);
  await tester.pumpAndSettle();
  await tester.tap(line);
  await tester.pumpAndSettle();
  _noError(tester);
}

void main() {
  group('the numbers', () {
    test('a ranking goes down to 1 and ties share a place: 1, 2, 2, 4', () {
      final s = _stats([
        _played('a', [
          for (var i = 0; i < 3; i++) _goal('OJO9'),
          for (var i = 0; i < 2; i++) _goal('RUF9'),
          for (var i = 0; i < 2; i++) _goal('OJO8'),
          _goal('RUF7'),
        ]),
      ]);
      final rows = _short(s.ranking(StatCategory.goals));
      expect([for (final r in rows) r.$1], [1, 2, 2, 4]);
      expect(rows.first, (1, 'OJO9', 3));
      expect(rows.last, (4, 'RUF7', 1));
      expect(_short(s.ranking(StatCategory.goals, teams: true)), [
        (1, 'OJO', 5),
        (2, 'RUF', 3),
      ]);
    });

    test('an own goal: for the other team, for no scorer', () {
      final s = _stats([
        _played('a', [_goal('RUF4', kind: GoalKind.own)]),
      ]);
      expect(s.ranking(StatCategory.goals), isEmpty);
      expect(_short(s.ranking(StatCategory.goals, teams: true)), [
        (1, 'OJO', 1),
      ]);
      expect(_short(s.ranking(StatCategory.ownGoals)), [(1, 'RUF4', 1)]);
      expect(s.total(StatCategory.goals), 1);
    });

    test('each kind of goal is its own category', () {
      final s = _stats([
        _played('a', [
          _goal('OJO9', kind: GoalKind.header, assist: 'OJO7'),
          _goal('OJO9', kind: GoalKind.freeKick),
          _goal('OJO9', kind: GoalKind.penalty),
          const MatchEvent(
            id: 0,
            type: MatchEventType.miss,
            teamId: 'RUF',
            playerId: 'RUF9',
            minute: 70,
          ),
        ]),
      ]);
      expect(_short(s.ranking(StatCategory.headers)), [(1, 'OJO9', 1)]);
      expect(_short(s.ranking(StatCategory.freeKicks)), [(1, 'OJO9', 1)]);
      expect(_short(s.ranking(StatCategory.assists)), [(1, 'OJO7', 1)]);
      final pens = s.ranking(StatCategory.penalties);
      expect(_short(pens), [(1, 'OJO9', 1), (2, 'RUF9', 0)]);
      expect(pens.last.missed, 1);
      expect(s.goals, 3, reason: 'a missed penalty is no goal');
    });

    test('a second yellow is a red; a coach only counts for the team', () {
      final s = _stats([
        _played('a', [
          _card('OJO', 'OJO5'),
          _card('OJO', 'OJO5', minute: 60, reason: ''),
          _card('RUF', 'RUF5', red: true, reason: 'Violent conduct'),
          _card('OJO', 'official-1', reason: 'He threw a bottle'),
        ]),
      ]);
      expect((s.yellows, s.straightReds, s.secondYellows), (2, 1, 1));
      final players = s.ranking(StatCategory.cards);
      expect(_short(players), [(1, 'OJO5', 2), (2, 'RUF5', 1)]);
      expect((players.first.yellow, players.first.red), (1, 1));
      expect(_short(s.ranking(StatCategory.cards, teams: true)), [
        (1, 'OJO', 3),
        (2, 'RUF', 1),
      ]);
      expect(_short(s.ranking(StatCategory.red)), [
        (1, 'OJO5', 1),
        (1, 'RUF5', 1),
      ]);
      expect(s.total(StatCategory.yellow), 2);
      expect(s.reasons, contains((SeasonStats.otherReason, 1)));
      expect(s.reasons, contains(('Second yellow card', 1)));
    });

    test('a clean sheet: the keeper on the sheet, unless replaced', () {
      MatchEvent sub(String team) => MatchEvent(
        id: 0,
        type: MatchEventType.sub,
        teamId: team,
        playerId: '${team}1',
        onId: '${team}12',
        minute: 50,
      );
      final s = _stats([
        _played('a', [sub('RUF')]),
      ]);
      expect(_short(s.ranking(StatCategory.cleanSheets)), [(1, 'OJO1', 1)]);
      expect(s.total(StatCategory.cleanSheets), 2, reason: 'both teams');
    });

    test('abandoned and awarded: the pitch for goals, the FA for wins', () {
      final s = _stats([
        _played(
          'a',
          [_goal('RUF9')],
          end: const ReportEnd(ending: MatchEnding.abandoned, minute: 70),
          awarded: (home: 3, away: 0),
        ),
        _played(
          'b',
          [],
          end: const ReportEnd(ending: MatchEnding.noShow, teamId: 'RUF'),
        ),
      ]);
      expect(s.played, 1, reason: 'nobody kicked off in b');
      expect((s.homeGoals, s.awayGoals), (0, 1));
      expect((s.homeWins, s.awayWins, s.results), (1, 0, 1));
      expect(s.awarded, 1);
      expect(s.biggestWin, isNull, reason: 'it did not finish');
      expect(s.total(StatCategory.cleanSheets), 0);
      expect(_short(s.ranking(StatCategory.goals)), [(1, 'RUF9', 1)]);
    });

    test('Matches: planned without the cancelled, and what waits', () {
      final s = _stats(
        [_played('a', [])],
        others: [
          _match('later', at: DateTime(2027, 2)),
          _match('moved', status: FixtureStatus.postponed),
          _match('off', status: FixtureStatus.cancelled),
          _match('noReportYet'),
          _match(
            'toReview',
            result: const MatchResult(score: (home: 1, away: 0)),
          ),
        ],
      );
      expect((s.played, s.planned, s.stillToPlay), (1, 5, 2));
      expect((s.postponed, s.cancelled), (1, 1));
      expect(s.waitingForReport, 2);
      expect(s.goals, 0, reason: 'only approved reports count');
    });

    test('the filters: side, and league, cup or gala', () {
      final all = [
        _played('league', [_goal('OJO9')]),
        _played('cup', [_goal('OJO9')], competition: 'cup1'),
        _played('gala', [_goal('OJO9')], competition: 'gala1'),
        _played(
          'u15',
          [_goal('OJO9')],
          group: AgeGroup.u15,
          competition: '2026-27_juvenile-league',
        ),
      ];
      expect(_stats(all).goals, 3);
      for (final c in StatComp.values.skip(1)) {
        expect(_stats(all, comp: c).goals, 1, reason: c.label);
      }
      expect(_stats(all, side: StatSide.u15).goals, 1);
      expect(_stats(all, side: StatSide.u13).isEmpty, isTrue);
    });

    test('the season adds up, and agrees with the card on Home', () {
      final s = _stats(_season.played, others: _season.others);
      expect((s.played, s.planned, s.stillToPlay), (36, 52, 16));
      expect(GoalKind.values.fold(0, (n, k) => n + s.goalsOf(k)), s.goals);
      expect(s.total(StatCategory.goals), s.goals);
      expect(s.homeWins + s.draws + s.awayWins, 36);
      expect(s.total(StatCategory.cards), s.cards);
      final home = SeasonLeaders.of(s.fixtures, [
        for (final p in _season.played) p.$2,
      ]);
      final top = s.ranking(StatCategory.goals);
      expect(home.scorer!.count, top.first.count);
      expect(home.scorer!.others + 1, top.where((r) => r.place == 1).length);
      expect(
        home.cleanSheets!.count,
        s.ranking(StatCategory.cleanSheets, teams: true).first.count,
      );
    });
  });

  testWidgets('the card on Home opens the page, ← goes back', (tester) async {
    final router = await _pump(tester, at: Routes.adminHome);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    _noError(tester);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.textContaining('approved reports only'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SeasonStatsScreen), findsNothing);
    expect(router.state.uri.path, Routes.adminHome);
  });

  testWidgets('Overview: every part, and no protests before 4e', (
    tester,
  ) async {
    await _pump(tester, size: const Size(390, 2700));
    for (final t in [
      'Matches',
      '16 still to play',
      'of 52 matches',
      'postponed',
      'cancelled',
      'awarded',
      'Goals',
      'Free kick',
      'Results',
      'Biggest win',
      'Players',
      'Top scorers',
      'Discipline',
      'second yellow',
      'Teams with most cards',
      'Most common reasons',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    expect(find.text('protests'), findsNothing);
    expect(find.textContaining('without an approved report'), findsNothing);
    await _picture(tester, 'overview');
  });

  testWidgets('the dropdown: one category, only itself', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('statDropdown')));
    await tester.pumpAndSettle();
    for (final c in StatCategory.values) {
      expect(find.byKey(ValueKey('stat-${c.name}')), findsOneWidget);
    }
    await _picture(tester, 'dropdown');
    await tester.tap(find.byKey(const ValueKey('stat-assists')));
    await tester.pumpAndSettle();
    expect(find.text('assists · Division'), findsOneWidget);
    expect(find.text('Matches'), findsNothing);
    await _picture(tester, 'assists');

    await _pick(tester, StatCategory.cleanSheets);
    expect(find.text('Goalkeepers'), findsOneWidget);
    await _pick(tester, StatCategory.cards);
    await tester.tap(find.text('Teams'));
    await tester.pumpAndSettle();
    expect(find.text('All 10 shown'), findsOneWidget);
    await _picture(tester, 'cards-teams');
  });

  testWidgets('12 names, the next ones while scrolling, down to the end', (
    tester,
  ) async {
    await _pump(tester);
    await _pick(tester, StatCategory.goals);
    final everyone = _stats(_season.played).ranking(StatCategory.goals).length;
    expect(everyone, greaterThan(24));
    expect(find.text('Loading more, 12 of $everyone'), findsOneWidget);
    await _picture(tester, 'goals');
    final page = find.byType(SingleChildScrollView).first;
    for (var i = 0; i < 12; i++) {
      await tester.drag(page, const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    expect(find.text('All $everyone shown'), findsOneWidget);
    _noError(tester);
  });

  testWidgets('a tall screen is filled without scrolling', (tester) async {
    await _pump(tester, size: const Size(390, 5000));
    await _pick(tester, StatCategory.goals);
    expect(find.textContaining('Loading more'), findsNothing);
    expect(find.textContaining(' shown'), findsOneWidget);
  });

  testWidgets('search keeps the place; an unknown name says so', (
    tester,
  ) async {
    await _pump(tester);
    await _pick(tester, StatCategory.goals);
    final field = find.byKey(const ValueKey('statSearch'));
    await tester.enterText(field, 'potsin');
    await tester.pumpAndSettle();
    final found = searchRows(
      _stats(_season.played).ranking(StatCategory.goals),
      'potsin',
    );
    expect(find.text('All ${found.length} shown'), findsOneWidget);
    expect(find.text('Potsin United'), findsNWidgets(found.length));
    expect(find.text('${found.first.place}'), findsWidgets);
    await tester.enterText(field, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No match for “zzz”'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Loading more'), findsOneWidget);
  });

  testWidgets('a filter with nothing in it says why', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Cup'));
    await tester.pumpAndSettle();
    expect(find.text('No Cup matches yet'), findsOneWidget);
    await tester.tap(find.text('U15'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Juvenile U15 Cup match'), findsOneWidget);
    await _picture(tester, 'empty');
    await _pick(tester, StatCategory.red);
    expect(find.text('None yet'), findsOneWidget);
  });

  testWidgets('refused: an error with Try again, never zeros', (tester) async {
    await _pump(tester, refused: true);
    expect(find.text('Matches'), findsNothing);
    expect(find.textContaining('ry again'), findsWidgets);
  });

  testWidgets('a laptop: players and teams side by side', (tester) async {
    await _pump(tester, size: const Size(1200, 900));
    await _picture(tester, 'laptop-overview');
    expect(
      tester.getTopLeft(find.text('Matches')).dy,
      tester.getTopLeft(find.text('Players')).dy,
    );
    await _pick(tester, StatCategory.goals);
    expect(
      tester.getTopLeft(find.text('Players')).dy,
      tester.getTopLeft(find.text('Teams')).dy,
    );
    expect(find.text('Find a player or team'), findsOneWidget);
    await _picture(tester, 'laptop-goals');
  });

  for (final (name, size, text) in [
    ('320', const Size(320, 640), 1.0),
    ('375-large-text', const Size(375, 700), 1.6),
    ('tablet', const Size(768, 1000), 1.0),
    ('small-laptop', const Size(860, 640), 1.3),
  ]) {
    testWidgets('nothing overflows, dark: $name', (tester) async {
      await _pump(tester, size: size, text: text, look: Brightness.dark);
      await _picture(tester, '$name-dark');
      final page = find.byType(SingleChildScrollView).first;
      for (var i = 0; i < 9; i++) {
        await tester.drag(page, const Offset(0, -500));
        await tester.pumpAndSettle();
        _noError(tester);
      }
      await _picture(tester, '$name-dark-end');
      for (final c in [
        StatCategory.cards,
        StatCategory.penalties,
        StatCategory.goals,
      ]) {
        await tester.drag(page, const Offset(0, 9000));
        await tester.pumpAndSettle();
        await _pick(tester, c);
        await _picture(tester, '$name-dark-${c.name}');
      }
    });
  }
}
