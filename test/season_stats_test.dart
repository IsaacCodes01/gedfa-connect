// HT7: Season stats (mockup ht-home-screens.html, Season stats): the
// numbers, full rankings with shared places, the dropdown, the filters, the
// search and the names that load while scrolling. HT8: the two pictures to
// share, their numbers and the PNG itself.
// To look at the screens: SEASON_STATS_OUT=folder flutter test this file
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/utils/picture_out.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/season_stats_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/season_stats_entry.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/cup.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/data/stats_photos_provider.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_stats.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_leaders.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/domain/stats_picture.dart';
import 'package:gedfa_connect/features/match_reports/presentation/season_stats_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_picture_view.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ground.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ranking.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart'
    show shortName;
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/settings/data/data_saver_provider.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_pictures.dart';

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

/// A club with a very long name.
const _long = 'RSA';

FixtureSide _side(String id) => FixtureSide(
  id: id,
  name: _names[id]?.$1 ?? 'Gomoa Dominase Royal Stars Athletic Club',
  shortName: id,
  colour: Color(_names[id]?.$2 ?? 0xFF17345A),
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
  int round = 1,
}) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: competition,
  category: group == null ? Competition.division : Competition.juvenile,
  ageGroup: group,
  round: round,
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
  int minute = 20,
}) => MatchEvent(
  id: 0,
  type: MatchEventType.goal,
  teamId: player.substring(0, 3),
  playerId: player,
  minute: minute,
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
  int round = 1,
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
      round: round,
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
        minute: 5 + (i * 17 + kind.index * 31) % 85,
      );
    }

    played.add(
      _played('m$i', home: home, away: away, round: i ~/ 6 + 1, [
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
      for (var i = 0; i < 13; i++)
        _match('t$i', round: 7 + i ~/ 5, at: DateTime(2027, 2, i + 1)),
      for (var i = 0; i < 3; i++)
        _match('p$i', round: 9, status: FixtureStatus.postponed),
      _match('c0', round: 9, status: FixtureStatus.cancelled),
    ],
  );
}();

/// What everybody reads of [r]: written and read back.
MatchReport _copy(MatchReport r) =>
    matchStatsFrom({...matchStatsMap(r), 'season': '2026-27'})!;

const _club = Team(
  id: 'RUF',
  name: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Ojobi',
  categories: {Competition.division, Competition.juvenile},
  juvenileCategories: [AgeGroup.u15],
  adminUids: ['me'],
);

/// Everybody on every sheet, each with their own photo; the even ones are
/// juveniles who play in the Division.
List<Player> _everyone() => [
  for (final code in {
    for (final (f, _) in _season.played) ...{f.home.id, f.away.id},
  })
    for (var i = 1; i <= 14; i++)
      Player(
        id: '$code$i',
        teamId: code,
        teamName: code,
        category: i.isEven ? Competition.juvenile : Competition.division,
        ageGroup: i.isEven ? AgeGroup.u17 : null,
        fullName: '$code $i',
        dob: DateTime(2000),
        position: Position.gk,
        jerseyNo: i,
        photoUrl: 'https://photo/$code$i',
        status: ApprovalStatus.approved,
      ),
];

Future<void> _tapKey(WidgetTester tester, String key) =>
    _press(tester, find.byKey(ValueKey(key)));

// ---------- The screen ----------

Future<GoRouter> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 860),
  Brightness look = Brightness.light,
  double text = 1,
  List<(Fixture, MatchReport)>? played,
  List<Fixture>? others,
  bool refused = false,
  PictureOut? out,
  List<Player> players = const [],
  UserRole role = UserRole.faAdmin,
  String at = Routes.adminStats,
  bool saver = false,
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
      GoRoute(
        path: Routes.teamHome,
        builder: (_, _) => const Scaffold(
          body: SeasonStatsEntry(crest: Icon(Icons.shield_rounded)),
        ),
        routes: [
          GoRoute(
            path: 'stats',
            builder: (_, state) => SeasonStatsScreen(
              viewer: UserRole.teamAdmin,
              mine: state.uri.queryParameters['view'] == 'mine',
            ),
          ),
        ],
      ),
      GoRoute(
        path: Routes.referee,
        builder: (_, _) => const Scaffold(body: SeasonStatsEntry()),
        routes: [
          GoRoute(
            path: 'stats',
            builder: (_, _) =>
                const SeasonStatsScreen(viewer: UserRole.referee),
          ),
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
        // The screens only get the short copies (Season Stats 2, D)
        matchStatsProvider.overrideWith(
          (ref) => refused
              ? Stream.error(StateError('permission-denied'))
              : Stream.value([for (final p in reports) _copy(p.$2)]),
        ),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            AppUser(
              uid: 'me',
              role: role,
              teamId: role == UserRole.teamAdmin ? _club.id : null,
            ),
          ),
        ),
        myTeamProvider.overrideWith(
          (ref) => Stream.value(role == UserRole.teamAdmin ? _club : null),
        ),
        teamPlayersProvider.overrideWith(
          (ref) => Stream.value([
            for (final p in players)
              if (p.teamId == _club.id) p,
          ]),
        ),
        checkPhotosProvider.overrideWith(
          (ref) async => {for (final p in players) p.id: p.photoUrl},
        ),
        seasonCupsProvider.overrideWith((ref) => Stream.value([_gala])),
        allPlayersProvider.overrideWith((ref) => Stream.value(players)),
        pictureOutProvider.overrideWithValue(out ?? _FakeOut()),
        if (saver) dataSaverProvider.overrideWith(_SaverOn.new),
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

/// The phone's share list and downloads, on paper.
class _FakeOut extends PictureOut {
  _FakeOut({this.canShare = true, this.fails = false, this.chooses = true});

  @override
  final bool canShare;
  final bool fails;
  final bool chooses;
  final sent = <(String, String, Uint8List)>[];

  bool _take(String how, PictureFile p) {
    if (fails) throw StateError('no');
    sent.add((how, p.name, p.png));
    return chooses;
  }

  @override
  Future<bool> share(List<PictureFile> pictures, {Rect? from}) async =>
      [for (final p in pictures) _take('share', p)].last;

  @override
  Future<bool> save(PictureFile picture) async => _take('save', picture);
}

class _SaverOn extends DataSaverNotifier {
  @override
  bool build() => true;
}

/// The test's pink photo is really on this PNG.
Future<bool> _pink(WidgetTester tester, Uint8List png) async =>
    (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(png);
      final image = (await codec.getNextFrame()).image;
      final data = (await image.toByteData())!;
      for (var i = 0; i < data.lengthInBytes; i += 4) {
        if (data.getUint32(i) == 0xFF00FFFF) return true;
      }
      return false;
    }))!;

/// The picture is made for real: wait until Download can be pressed.
Future<void> _made(WidgetTester tester) async {
  bool ready() =>
      tester
          .widget<ButtonStyleButton>(
            find.byKey(const ValueKey('downloadPicture')),
          )
          .onPressed !=
      null;
  for (var i = 0; i < 100 && !ready(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(ready(), isTrue, reason: 'the picture was never made');
  await tester.pumpAndSettle();
  _noError(tester);
}

Future<void> _openShare(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Share a picture'));
  await tester.pumpAndSettle();
  await _made(tester);
}

/// Another picture of the list, and wait until it is made.
Future<void> _kind(WidgetTester tester, PictureKind kind) async {
  await _press(tester, find.byKey(const ValueKey('pictureKind')));
  await _press(tester, find.byKey(ValueKey('picture-${kind.name}')));
  await _made(tester);
}

Future<void> _press(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
  _noError(tester);
}

void _keep(String name, Uint8List png) {
  final out = Platform.environment['SEASON_STATS_OUT'];
  if (out != null) {
    File('$out/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png);
  }
}

/// "Goals 3" for every box.
Map<String, int> _boxes(StatsPicture p) => {
  for (final row in (p.content as BoxesContent).rows)
    for (final b in row) b.label: b.count,
};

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

Future<void> _openSearch(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Search'));
  await tester.pumpAndSettle();
  _noError(tester);
}

/// "comp-cup", "side-u15": opens that dropdown and picks the line.
Future<void> _filter(WidgetTester tester, String line) async {
  await tester.tap(find.byKey(ValueKey('${line.split('-').first}Dropdown')));
  await tester.pumpAndSettle();
  _noError(tester);
  await tester.tap(find.byKey(ValueKey(line)));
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
      expect(s.reasons, contains((ReportReasons.other, 1)));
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

  group('The pictures to share (HT8)', () {
    StatsPicture general(SeasonStats s, {StatComp comp = StatComp.league}) =>
        StatsPicture.general(
          s,
          side: StatSide.division,
          comp: comp,
          season: '2026/27',
        );
    StatsPicture day(
      SeasonStats s,
      int round, {
      StatComp comp = StatComp.league,
    }) => StatsPicture.matchday(
      s,
      round: round,
      side: StatSide.division,
      comp: comp,
      season: '2026/27',
    );

    test('one matchday: only its matches, and it says what is missing', () {
      final s = _stats(
        [
          _played('a', [_goal('OJO9'), _goal('RUF9'), _goal('OJO9')], round: 1),
          _played('b', [_goal('RUF9')], round: 2),
          _played('c', [], round: 2),
          _played('g', [_goal('OJO9')], round: 2, competition: 'gala1'),
        ],
        others: [_match('d', round: 2), _match('e', round: 3)],
      );
      expect([for (final d in s.matchdays) d.round], [2, 1]);
      // "All" means the league: a Gala has no matchday 2
      final two = day(s, 2, comp: StatComp.all);
      expect((two.category, two.competition), ('Division 3', 'League'));
      expect(_boxes(two), {
        'Matches': 2,
        'Home wins': 0,
        'Away wins': 1,
        'Draws': 1,
        'Goals': 1,
        'Home goals': 0,
        'Away goals': 1,
        'Yellow cards': 0,
        'Red cards': 0,
      });
      expect(two.missing, 1);
      expect(day(s, 1).missing, 0);
      expect(_boxes(day(s, 1))['Home goals'], 2);
      expect(two.fileName, 'gedfa-matchday-2-division-league-2026-27.png');
    });

    test('the halves: 45 is the first, 46 the second; extra time neither', () {
      final s = _stats([
        _played('a', [
          for (final m in [1, 45, 46, 90, 91, 120]) _goal('OJO9', minute: m),
        ]),
      ]);
      expect((s.goalsInHalf(1), s.goalsInHalf(2), s.goals), (2, 2, 6));
      // U13 play 25 minutes each way
      final small = _stats(side: StatSide.u13, [
        _played('b', group: AgeGroup.u13, [
          for (final m in [25, 26, 45]) _goal('OJO9', minute: m),
        ]),
      ]);
      expect((small.goalsInHalf(1), small.goalsInHalf(2)), (1, 2));
    });

    test('general: red counts second yellows, awarded = scored + missed', () {
      final s = _stats([
        _played('a', [
          _goal('OJO9', kind: GoalKind.penalty),
          _goal('RUF4', kind: GoalKind.own),
          const MatchEvent(
            id: 0,
            type: MatchEventType.miss,
            teamId: 'OJO',
            playerId: 'OJO9',
            minute: 60,
          ),
          _card('RUF', 'RUF5'),
          _card('RUF', 'RUF5', minute: 70),
          _card('OJO', 'OJO3', red: true),
        ]),
      ]);
      final b = _boxes(general(s));
      expect(b['Penalties awarded'], 2);
      expect(b['Penalties scored'], 1);
      expect(b['Penalties missed'], 1);
      expect(b['Own goals'], 1);
      expect(b['Red cards'], 2);
      expect(b['Yellow cards'], s.yellows);
      expect((general(s).content as BoxesContent).rows.map((r) => r.length), [
        4,
        4,
        4,
        4,
      ]);
    });

    test('awarded by the FA: Matches = wins + draws; the goals stay', () {
      final s = _stats([
        _played('a', [_goal('OJO9')], awarded: (home: 0, away: 3)),
        _played(
          'b',
          [],
          end: const ReportEnd(ending: MatchEnding.noShow),
          awarded: (home: 3, away: 0),
        ),
      ]);
      final b = _boxes(general(s));
      expect(b['Matches'], 2);
      expect(b['Home wins']! + b['Away wins']! + b['Draws']!, 2);
      expect((b['Away wins'], b['Goals'], b['Home goals']), (1, 1, 1));
    });

    test('"After matchday 2" only when nothing before it is missing', () {
      final two = [_played('a', []), _played('b', [], round: 2)];
      expect(general(_stats(two)).sideSmall, 'After matchday 2');
      expect(general(_stats(two), comp: StatComp.all).sideSmall, 'So far');
      final gap = _stats(two, others: [_match('c')]);
      expect(general(gap).sideSmall, 'So far');
      final later = _stats(two, others: [_match('c', round: 3)]);
      expect(general(later).sideSmall, 'After matchday 2');
    });
  });

  testWidgets('Share a picture: a real PNG of 1080 × 1350', (tester) async {
    final out = _FakeOut();
    await _pump(tester, out: out);
    await _openShare(tester);
    // Overview: General stats first
    expect(find.byKey(const ValueKey('pictureMatchday')), findsNothing);
    await _kind(tester, PictureKind.facts);
    await _picture(tester, 'share-matchday');
    expect(find.textContaining('It follows the filters'), findsOneWidget);
    expect(find.textContaining('Matchday 6 · '), findsOneWidget);
    expect(find.textContaining("counted"), findsNothing);

    await _press(tester, find.text('Share'));
    await _kind(tester, PictureKind.general);
    expect(find.byKey(const ValueKey('pictureMatchday')), findsNothing);
    await _picture(tester, 'share-general');
    await _press(tester, find.text('Download'));
    expect(find.text('Saved. Look in your downloads.'), findsOneWidget);

    expect(
      [for (final s in out.sent) (s.$1, s.$2)],
      [
        ('share', 'gedfa-matchday-6-division-league-2026-27.png'),
        ('save', 'gedfa-general-stats-division-2026-27.png'),
      ],
    );
    for (final (_, name, png) in out.sent) {
      _keep(name, png);
      expect(png.sublist(1, 4), 'PNG'.codeUnits);
      final size = ByteData.sublistView(png);
      expect((size.getUint32(16), size.getUint32(20)), (1080, 1350));
    }
    expect(out.sent.first.$3, isNot(out.sent.last.$3));
  });

  group("a club's own lists (My team 2, B)", () {
    // RUF: 9 has three, 8 and 7 two each, 6 one; OJO has more than all
    final s = _stats([
      _played('a', [
        for (final p in ['9', '9', '9', '8', '8', '7', '7', '6'])
          _goal('RUF$p', assist: p == '6' ? 'RUF5' : null),
        for (var i = 0; i < 5; i++) _goal('OJO7', kind: GoalKind.freeKick),
        _card('RUF', 'RUF4'),
        _card('OJO', 'OJO4', red: true),
      ]),
    ]);
    List<StatsPicture> own(
      SeasonStats s,
      StatCategory c, {
      PictureSize size = PictureSize.post,
      bool all = false,
    }) => StatsPicture.list(
      s,
      category: c,
      teams: false,
      side: StatSide.division,
      comp: StatComp.all,
      season: '2026/27',
      size: size,
      all: all,
      own: 'RUF',
    );
    ListContent content(StatsPicture p) => p.content as ListContent;

    test('only its own players, the places inside the team', () {
      final p = own(s, StatCategory.goals).single;
      final c = content(p);
      expect(_short(c.rows), [
        (1, 'RUF9', 3),
        (2, 'RUF8', 2),
        (2, 'RUF7', 2),
        (4, 'RUF6', 1),
      ], reason: 'by place, then by name');
      expect((c.leader, c.solo, c.own?.id), (true, false, 'RUF'));
      expect(p.titleLines, ['Our top', 'scorers']);
      expect(p.category, 'Division 3');
      expect(p.fileName, 'gedfa-royal-unique-fc-goals-division-2026-27.png');
      // The league's own places are as they were
      expect(s.ranking(StatCategory.goals).first.id, 'OJO7');
      expect(
        s.ranking(StatCategory.goals).firstWhere((r) => r.id == 'RUF9').place,
        2,
      );
      // Everything of the whole season too
      final season = _stats(_season.played);
      for (final (c, n) in StatsPicture.ownLists(season, 'RUF')) {
        final rows = [
          for (final p in own(season, c, all: true)) ...content(p).rows,
        ];
        expect(rows, hasLength(n));
        expect(rows.every((r) => r.playerId!.startsWith('RUF')), isTrue);
      }
    });

    test('a stat nobody has is not offered', () {
      expect(StatsPicture.ownLists(s, 'RUF'), [
        (StatCategory.goals, 4),
        (StatCategory.assists, 1),
        (StatCategory.cards, 1),
        (StatCategory.yellow, 1),
      ]);
      expect(
        StatsPicture.ownLists(s, 'OJO').map((l) => l.$1),
        containsAll([StatCategory.freeKicks, StatCategory.red]),
      );
      // Only a missed penalty isn't a place
      final missed = _stats([
        _played('a', [
          MatchEvent(
            id: 0,
            type: MatchEventType.miss,
            teamId: 'RUF',
            playerId: 'RUF9',
            minute: 5,
          ),
        ]),
      ]);
      expect(
        StatsPicture.ownLists(missed, 'RUF').map((l) => l.$1),
        isNot(contains(StatCategory.penalties)),
      );
    });

    test('one name: a big card, never for a card or an own goal', () {
      expect(content(own(s, StatCategory.assists).single).solo, isTrue);
      expect(content(own(s, StatCategory.yellow).single).solo, isFalse);
      expect(content(own(s, StatCategory.cards).single).solo, isFalse);
      final og = _stats([
        _played('a', [_goal('RUF9', kind: GoalKind.own)]),
      ]);
      expect(content(own(og, StatCategory.ownGoals).single).solo, isFalse);
      // The FA's list of one name stays as it was
      final fa = StatsPicture.list(
        s,
        category: StatCategory.assists,
        teams: false,
        side: StatSide.division,
        comp: StatComp.all,
        season: '2026/27',
      ).single;
      expect((content(fa).solo, content(fa).own), (false, null));
      expect(fa.titleLines, ['Most', 'assists']);
    });

    test('many names: 7 then 8 on a post, 9 then 10 on a story', () {
      final many = _stats([
        _played('a', [
          for (var i = 1; i <= 14; i++)
            for (var n = 0; n < (i == 9 ? 2 : 1); n++) _goal('RUF$i'),
        ]),
      ]);
      expect(
        [
          for (final p in own(many, StatCategory.goals, all: true))
            content(p).rows.length,
        ],
        [7, 7],
      );
      expect(
        [
          for (final p in own(
            many,
            StatCategory.goals,
            all: true,
            size: PictureSize.story,
          ))
            content(p).rows.length,
        ],
        [9, 5],
      );
      final top = content(own(many, StatCategory.goals).single);
      expect(top.rows, hasLength(7));
      expect(top.rest, 'and 7 more with 1');
    });

    test('1 goal, 2 goals, 1 penalty', () {
      expect(StatCategory.goals.unitFor(1), 'goal');
      expect(StatCategory.goals.unitFor(2), 'goals');
      expect(StatCategory.penalties.unitFor(1), 'penalty');
      expect(StatCategory.cleanSheets.unitFor(1), 'clean sheet');
    });

    for (final (who, juvenile) in [
      ('an adult: the photo', false),
      ('a juvenile in the Division: never the photo', true),
    ]) {
      testWidgets('the sheet opens on the sorted stat; $who', (tester) async {
        final net = FakePictures.start();
        final png = await onePng(tester, const Color(0xFFFF00FF));
        final out = _FakeOut();
        Player player(String id, String team) => Player(
          id: id,
          teamId: team,
          teamName: team,
          category: juvenile ? Competition.juvenile : Competition.division,
          ageGroup: juvenile ? AgeGroup.u17 : null,
          fullName: id,
          dob: DateTime(2000),
          position: Position.gk,
          jerseyNo: 9,
          photoUrl: 'https://pictures/$id',
          status: ApprovalStatus.approved,
        );
        await _pump(
          tester,
          role: UserRole.teamAdmin,
          at: '${Routes.teamHome}/stats?view=mine',
          out: out,
          saver: true,
          players: [player('RUF5', 'RUF'), player('OJO7', 'OJO')],
          played: [
            _played('a', [
              _goal('RUF9', assist: 'RUF5'),
              for (var i = 0; i < 5; i++) _goal('OJO7', assist: 'OJO6'),
            ]),
          ],
          others: [],
        );
        await _tapKey(tester, 'sort-assists');
        await tester.tap(find.byTooltip('Share a picture'));
        await tester.pumpAndSettle();
        await settleImages(tester);
        if (!juvenile) net.send('https://pictures/RUF5', png);
        await _made(tester);
        expect(net.asked, juvenile ? isEmpty : ['https://pictures/RUF5']);
        await _press(tester, find.text('Download'));
        final (_, name, picture) = out.sent.single;
        expect(name, startsWith('gedfa-royal-unique-fc-assists'));
        expect(await _pink(tester, picture), !juvenile);
        _keep('own-solo-${juvenile ? 'crest' : 'photo'}.png', picture);
        net.stop();
      });
    }
  });

  group('a picture waits for the real photo (My team 2, C)', () {
    bool canDownload(WidgetTester tester) =>
        tester
            .widget<ButtonStyleButton>(
              find.byKey(const ValueKey('downloadPicture')),
            )
            .onPressed !=
        null;

    /// The Goals list with the photo of the first place on its way.
    Future<(FakePictures, String, _FakeOut)> open(WidgetTester tester) async {
      final net = FakePictures.start();
      addTearDown(net.stop);
      final out = _FakeOut();
      final player = Player(
        id: 'RUF9',
        teamId: 'RUF',
        teamName: 'RUF',
        category: Competition.division,
        fullName: 'First Place',
        dob: DateTime(2000),
        position: Position.gk,
        jerseyNo: 9,
        photoUrl: 'https://pictures/first',
        status: ApprovalStatus.approved,
      );
      // Data saver: only the picture itself asks for the photo
      await _pump(
        tester,
        out: out,
        players: [player],
        saver: true,
        played: [
          _played('a', [_goal('RUF9'), _goal('RUF9'), _goal('OJO7')]),
        ],
        others: [],
      );
      await _pick(tester, StatCategory.goals);
      await tester.tap(find.byTooltip('Share a picture'));
      await tester.pumpAndSettle();
      await settleImages(tester);
      return (net, player.photoUrl!, out);
    }

    testWidgets('slow: it says so and waits, then the real photo', (
      tester,
    ) async {
      final png = await onePng(tester, const Color(0xFFFF00FF));
      final (net, url, out) = await open(tester);
      expect(canDownload(tester), isFalse);
      expect(find.text('Making your picture…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 13));
      expect(
        find.text(
          '1 photo is still loading. The picture is made when it is here.',
        ),
        findsOneWidget,
      );
      expect(find.text('Waiting for the photo…'), findsOneWidget);
      expect(canDownload(tester), isFalse);
      _noError(tester);
      await _picture(tester, 'share-photo-slow');

      net.send(url, png);
      await _made(tester);
      expect(find.textContaining('still loading'), findsNothing);
      await _press(tester, find.text('Download'));
      expect(await _pink(tester, out.sent.single.$3), isTrue);
      _keep('share-photo-came.png', out.sent.single.$3);
      net.stop();
    });

    testWidgets('failed: nothing is made; Try again gets the photo', (
      tester,
    ) async {
      final png = await onePng(tester, const Color(0xFFFF00FF));
      final (net, url, out) = await open(tester);
      net.fail(url);
      await settleImages(tester);
      expect(find.text("1 photo couldn't load."), findsOneWidget);
      expect(find.text('No picture yet'), findsOneWidget);
      expect(canDownload(tester), isFalse);
      _noError(tester);
      await _picture(tester, 'share-photo-failed');

      final asked = net.asked.length;
      await _press(tester, find.text('Try again'));
      await settleImages(tester);
      expect(net.asked.length, asked + 1);
      expect(canDownload(tester), isFalse);
      net.send(url, png);
      await _made(tester);
      await _press(tester, find.text('Download'));
      expect(await _pink(tester, out.sent.single.$3), isTrue);
      net.stop();
    });

    testWidgets('failed: the crest, only because the person chose it', (
      tester,
    ) async {
      final (net, url, out) = await open(tester);
      net.fail(url);
      await settleImages(tester);
      await _press(tester, find.text('Use the crest instead'));
      await _made(tester);
      expect(find.textContaining("couldn't load"), findsNothing);
      await _press(tester, find.text('Download'));
      expect(await _pink(tester, out.sent.single.$3), isFalse);
      _keep('share-photo-crest.png', out.sent.single.$3);
      // Another size doesn't ask again
      await _press(tester, find.text('Story'));
      await _made(tester);
      net.stop();
    });
  });

  testWidgets('another matchday makes another picture', (tester) async {
    final out = _FakeOut();
    await _pump(tester, out: out);
    await _openShare(tester);
    await _kind(tester, PictureKind.facts);
    await _press(tester, find.byKey(const ValueKey('pictureMatchday')));
    await _picture(tester, 'share-matchday-menu');
    await _press(tester, find.byKey(const ValueKey('picture-matchday-2')));
    await _made(tester);
    await _press(tester, find.text('Share'));
    expect(out.sent.single.$2, contains('matchday-2-'));
    expect(
      tester
          .widget<StatsPictureView>(find.byType(StatsPictureView))
          .picture
          .side,
      'Matchday 2',
    );
  });

  testWidgets('a browser that cannot share: only Download PNG', (tester) async {
    await _pump(
      tester,
      size: const Size(1200, 900),
      out: _FakeOut(canShare: false),
    );
    await _openShare(tester);
    await _picture(tester, 'share-laptop');
    expect(find.text('Download PNG'), findsOneWidget);
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('failed: it says so; closed without choosing: nothing', (
    tester,
  ) async {
    await _pump(tester, out: _FakeOut(fails: true));
    await _openShare(tester);
    await _press(tester, find.text('Share'));
    expect(find.textContaining('could not be shared'), findsOneWidget);
    await _press(tester, find.text('Download'));
    expect(find.textContaining('could not be saved'), findsOneWidget);

    await _pump(tester, out: _FakeOut(chooses: false));
    await _openShare(tester);
    await _press(tester, find.text('Download'));
    expect(find.textContaining('Saved'), findsNothing);
  });

  testWidgets('a match of the matchday is missing: a note', (tester) async {
    await _pump(tester, played: [_played('a', [])], others: [_match('b')]);
    await _openShare(tester);
    await _kind(tester, PictureKind.facts);
    expect(
      find.textContaining("1 match of this matchday isn't counted"),
      findsOneWidget,
    );
    await _picture(tester, 'share-missing');
  });

  testWidgets('only cup matches: General stats, no matchday', (tester) async {
    await _pump(
      tester,
      played: [_played('a', competition: 'gala1', [])],
      others: [],
    );
    await _openShare(tester);
    await _press(tester, find.byKey(const ValueKey('pictureKind')));
    expect(find.text('Matchday facts'), findsNothing);
    expect(find.text('Coming fixtures'), findsNothing);
    expect(find.byKey(const ValueKey('pictureMatchday')), findsNothing);
  });

  group('the lists and the coming matches (Season Stats 2, C)', () {
    List<StatsPicture> list(
      SeasonStats s, {
      StatCategory category = StatCategory.goals,
      bool teams = false,
      bool all = false,
      PictureSize size = PictureSize.post,
    }) => StatsPicture.list(
      s,
      category: category,
      teams: teams,
      side: StatSide.division,
      comp: StatComp.league,
      season: '2026/27',
      size: size,
      all: all,
    );
    ListContent content(StatsPicture p) => p.content as ListContent;
    final season = _stats(_season.played);

    test('Top 8, or everybody once on numbered pictures', () {
      final everyone = season.ranking(StatCategory.goals);
      final top = list(season).single;
      expect(content(top).rows, everyone.take(8));
      expect((top.page, top.pages), (1, 1));
      for (final size in PictureSize.values) {
        final n = StatsPicture.listLength(
          season,
          category: StatCategory.goals,
          teams: false,
          size: size,
        );
        final all = list(season, all: true, size: size);
        expect(all.length, n.pages);
        expect([for (final p in all) ...content(p).rows], everyone);
        expect(all.last.fileName, contains('${n.pages}-of-${n.pages}.png'));
        expect(all.every((p) => content(p).rows.length <= size.rows), isTrue);
        expect(all.any((p) => content(p).rest != null), isFalse);
      }
      expect(
        list(season, size: PictureSize.story).single.fileName,
        'gedfa-goals-players-division-league-2026-27-story.png',
      );
    });

    test('nobody level with the last name is left out in silence', () {
      final rows = season.ranking(StatCategory.goals);
      final level = rows.skip(8).where((r) => r.count == rows[7].count);
      expect(
        content(list(season).single).rest,
        level.isEmpty
            ? '${rows.length - 8} more in GEDFA Connect'
            : 'and ${level.length} more with ${rows[7].count}',
      );
    });

    test('the big place only for one alone in first place', () {
      final alone = _stats([
        _played('a', [_goal('OJO9'), _goal('OJO9'), _goal('RUF9')]),
      ]);
      final level = _stats([
        _played('a', [_goal('OJO9'), _goal('RUF9')]),
      ]);
      expect(content(list(alone).single).leader, isTrue);
      expect(content(list(level).single).leader, isFalse);
    });

    test('a missed penalty is no place in Penalties scored', () {
      final s = _stats([
        _played('a', [
          _goal('OJO9', kind: GoalKind.penalty),
          const MatchEvent(
            id: 0,
            type: MatchEventType.miss,
            teamId: 'RUF',
            playerId: 'RUF9',
            minute: 60,
          ),
        ]),
      ]);
      expect(s.ranking(StatCategory.penalties), hasLength(2));
      final p = list(s, category: StatCategory.penalties).single;
      expect(content(p).rows, hasLength(1));
    });

    test('photos: never of a juvenile, also in the Division', () {
      Player player(Competition c) => Player(
        id: 'p',
        teamId: 'OJO',
        teamName: 'Ojobi Rangers',
        category: c,
        ageGroup: c == Competition.juvenile ? AgeGroup.u17 : null,
        fullName: 'Kofi Mensah',
        dob: DateTime(2000),
        position: Position.gk,
        jerseyNo: 9,
        photoUrl: 'https://photo',
        status: ApprovalStatus.approved,
      );
      final grown = player(Competition.division);
      final child = player(Competition.juvenile);
      expect(photoForPicture(grown, StatSide.division), 'https://photo');
      expect(photoForPicture(child, StatSide.division), isNull);
      expect(photoForPicture(null, StatSide.division), isNull);
      for (final side in StatSide.values.skip(1)) {
        expect(photoForPicture(grown, side), isNull);
        expect(photoForPicture(child, side), isNull);
      }
    });

    List<StatsPicture> coming(
      SeasonStats s,
      int round, [
      PictureSize size = PictureSize.post,
    ]) => StatsPicture.fixtures(
      s,
      round: round,
      side: StatSide.division,
      comp: StatComp.all,
      season: '2026/27',
      size: size,
    );
    List<(String, List<String>)> days(StatsPicture p) => [
      for (final (day, matches) in (p.content as FixturesContent).days)
        (day, [for (final f in matches) f.id]),
    ];

    test('coming fixtures: by day and time, not played, not cancelled', () {
      final s = _stats(
        [],
        others: [
          _match('sun', round: 8, at: DateTime(2027, 1, 10, 14)),
          _match('late', round: 8, at: DateTime(2027, 1, 9, 16)),
          _match('early', round: 8, at: DateTime(2027, 1, 9, 13)),
          _match('gone', round: 8, at: DateTime(2027, 1, 4)),
          _match('off', round: 8, status: FixtureStatus.cancelled),
          _match('wait', round: 8, status: FixtureStatus.postponed),
          _match('only', round: 9, status: FixtureStatus.postponed),
          _match('cup', round: 8, competition: 'gala1', at: DateTime(2027, 2)),
        ],
      );
      expect([for (final d in s.comingMatchdays) d.round], [8]);
      final p = coming(s, 8).single;
      expect(
        [for (final (day, ids) in days(p)) '$day: ${ids.join(', ')}'],
        [
          'Saturday, 9 January 2027: early, late',
          'Sunday, 10 January 2027: sun',
          'Date to come: wait',
        ],
      );
      expect(
        p.fileName,
        'gedfa-fixtures-matchday-8-division-league-2026-27.png',
      );
      expect((p.category, p.competition), ('Division 3', 'League'));
    });

    test('many matches: numbered pictures, each under its day', () {
      final s = _stats(
        [],
        others: [
          for (var i = 0; i < 12; i++)
            _match('$i', round: 8, at: DateTime(2027, 1, 9, 8 + i)),
        ],
      );
      final pages = coming(s, 8);
      expect([for (final p in pages) days(p).single.$2.length], [5, 5, 2]);
      expect({for (final p in pages) days(p).single.$1}, hasLength(1));
      expect(pages[1].fileName, contains('2-of-3'));
    });
  });

  group('the short copy and My team (Season Stats 2, D)', () {
    test('every number is the same from the copy', () {
      final from = _stats(_season.played, others: _season.others);
      final to = _stats([
        for (final (f, r) in _season.played) (f, _copy(r)),
      ], others: _season.others);
      List<String> rows(SeasonStats s, StatCategory c, bool teams) => [
        for (final r in s.ranking(c, teams: teams))
          '${r.place} ${r.playerId} ${r.name} ${r.team.id} ${r.count} '
              '${r.yellow} ${r.red} ${r.missed}',
      ];
      for (final c in StatCategory.values) {
        for (final teams in [false, true]) {
          expect(rows(to, c, teams), rows(from, c, teams), reason: '$c');
        }
      }
      expect(to.reasons, from.reasons);
      for (final n in <int Function(SeasonStats)>[
        (s) => s.played,
        (s) => s.settled,
        (s) => s.goals,
        (s) => s.homeGoals,
        (s) => s.goalsInHalf(1),
        (s) => s.goalsInHalf(2),
        (s) => s.homeWins,
        (s) => s.draws,
        (s) => s.secondYellows,
        (s) => s.straightReds,
        (s) => s.missedPenalties,
      ]) {
        expect(n(to), n(from));
      }
      expect(to.biggestWin?.$1.id, from.biggestWin?.$1.id);
      for (final k in GoalKind.values) {
        expect(to.goalsOf(k), from.goalsOf(k));
      }
    });

    test('nothing private is in the copy', () {
      final report = MatchReport(
        fixtureId: 'f1',
        homeId: 'OJO',
        awayId: 'RUF',
        squads: {'OJO': _squad('OJO'), 'RUF': _squad('RUF')},
        addedTime: const {0: 2},
        events: const [
          MatchEvent(
            id: 1,
            type: MatchEventType.sub,
            teamId: 'OJO',
            playerId: 'OJO3',
            onId: 'OJO12',
            minute: 30,
            reason: ReportReasons.headInjury,
            serious: true,
          ),
          MatchEvent(
            id: 2,
            type: MatchEventType.card,
            teamId: 'OJO',
            playerId: 'OJO4',
            minute: 40,
            reason: 'Shouted SECRET at me',
          ),
          MatchEvent(
            id: 3,
            type: MatchEventType.card,
            teamId: 'OJO',
            playerId: 'official-1',
            minute: 41,
            reason: 'Dissent',
          ),
        ],
        end: const ReportEnd(
          ending: MatchEnding.abandoned,
          minute: 70,
          reason: 'SECRET crowd',
          incidents: ['SECRET'],
          ownIncident: 'SECRET',
          notes: 'SECRET',
          sheetPhotoUrl: 'SECRET',
        ),
        signedBy: 'SECRET referee',
      );
      final map = matchStatsMap(report);
      for (final word in ['SECRET', 'injury', 'serious', 'Ato Coach']) {
        expect('$map', isNot(contains(word)), reason: word);
      }
      // The rules allow only these
      expect(map.keys, {
        'fixtureId',
        'teamIds',
        'events',
        'addedTime',
        'squads',
        'end',
      });
      expect(map['end'], {'ending': 'abandoned', 'minute': 70});
      final read = matchStatsFrom(map)!;
      expect(
        [for (final e in read.events) e.reason],
        [null, ReportReasons.other, 'Dissent'],
      );
      expect(read.squad('OJO').official('official-1'), isNotNull);
      expect(read.stateOf('OJO', 'OJO12').onPitch, isTrue);
    });

    test('one team: the numbers of the rankings, wins from its own side', () {
      final s = _stats(_season.played);
      final team = s.teamSeason('RUF')!;
      final mine = [
        for (final (f, r) in _season.played)
          if (f.home.id == 'RUF' || f.away.id == 'RUF') (f, r),
      ];
      expect(team.played, mine.length);
      expect(team.won + team.drawn + team.lost, mine.length);
      var won = 0, conceded = 0;
      for (final (f, r) in mine) {
        final (h, a) = r.score();
        final (us, them) = f.home.id == 'RUF' ? (h, a) : (a, h);
        if (us > them) won++;
        conceded += them;
      }
      expect((team.won, team.conceded), (won, conceded));
      expect(
        team.total(StatCategory.goals),
        s
            .ranking(StatCategory.goals, teams: true)
            .firstWhere((r) => r.team.id == 'RUF')
            .count,
      );
      for (final c in TeamPlayer.columns) {
        final list = team.players(c);
        expect(list, isNotEmpty);
        for (var i = 1; i < list.length; i++) {
          expect(list[i].count(c), lessThanOrEqualTo(list[i - 1].count(c)));
        }
        // Nobody of another club
        expect(list.every((p) => p.id.startsWith('RUF')), isTrue);
      }
      expect(s.teamSeason('nobody'), isNull);
    });

    test('the clean sheets column: the goalkeeper who stayed on', () {
      expect(TeamPlayer.columns, [
        StatCategory.goals,
        StatCategory.assists,
        StatCategory.cleanSheets,
        StatCategory.yellow,
        StatCategory.red,
      ]);
      MatchEvent off(String out, String on) => MatchEvent(
        id: 0,
        type: MatchEventType.sub,
        teamId: 'RUF',
        playerId: out,
        onId: on,
        minute: 60,
      );
      final team = _stats([
        _played('a', [_goal('RUF9')]),
        _played('b', [], round: 2),
        // Replaced: nobody gets it, but the team does
        _played('c', [off('RUF1', 'RUF12')], round: 3),
        // Conceded one
        _played('d', [_goal('OJO7')], round: 4),
      ]).teamSeason('RUF')!;
      final by = team.players(StatCategory.cleanSheets);
      expect(
        (by.first.id, by.first.count(StatCategory.cleanSheets)),
        ('RUF1', 2),
      );
      expect(
        by.skip(1).every((p) => p.count(StatCategory.cleanSheets) == 0),
        isTrue,
      );
      // It has its own column now: not in the small text too
      expect(by.first.others, isEmpty);
      // Goals first, as before
      expect(team.players().first.id, 'RUF9');
    });

    test('a walkover the FA decided is a win, with no goals', () {
      final s = _stats([
        _played(
          'w',
          [],
          home: 'RUF',
          away: 'OJO',
          end: const ReportEnd(ending: MatchEnding.noShow, teamId: 'OJO'),
          awarded: (home: 3, away: 0),
        ),
      ]);
      final team = s.teamSeason('RUF')!;
      expect(team.record, '1 played · 1 won · 0 drawn · 0 lost');
      expect((team.total(StatCategory.goals), team.conceded), (0, 0));
      expect(s.teamSeason('OJO')!.lost, 1);
      expect(team.players(), isEmpty);
    });
  });

  // Each picture is drawn for real: anything too big for it is an error
  for (final size in PictureSize.values) {
    testWidgets('every picture fits, ${size.label}', (tester) async {
      tester.view
        ..physicalSize = Size(size.width, size.height)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final s = _stats(_season.played);
      const side = StatSide.division;
      const comp = StatComp.league;
      const season = '2026/27';
      final long = [
        for (var i = 0; i < 12; i++)
          _match(
            '$i',
            home: _long,
            away: i.isEven ? 'RUF' : _long,
            round: 8,
            at: DateTime(2027, 1, 9 + i ~/ 3, 8 + i),
          ),
        _match('p', round: 8, status: FixtureStatus.postponed),
      ];
      final all = {
        for (final c in StatCategory.values.skip(1))
          for (final teams in [false, true])
            for (final everyone in [false, true])
              for (final p in StatsPicture.list(
                s,
                category: c,
                teams: teams,
                side: side,
                comp: comp,
                season: season,
                size: size,
                all: everyone,
              ))
                '${c.name}-${teams ? 'teams' : 'players'}'
                        '${everyone ? '-all-${p.page}' : ''}':
                    p,
        'general': StatsPicture.general(
          s,
          side: side,
          comp: comp,
          season: season,
          size: size,
        ),
        // A club's own
        'our-season': StatsPicture.ourSeason(
          s.teamSeason('RUF')!,
          side: side,
          comp: comp,
          season: season,
          size: size,
        ),
        for (final p in StatsPicture.ourPlayers(
          s.teamSeason('RUF')!,
          side: side,
          comp: comp,
          season: season,
          size: size,
        ))
          'our-players-${p.page}': p,
        for (final (c, _) in StatsPicture.ownLists(s, 'RUF'))
          for (final p in StatsPicture.list(
            s,
            category: c,
            teams: false,
            side: side,
            comp: comp,
            season: season,
            size: size,
            all: c == StatCategory.goals,
            own: 'RUF',
          ))
            'own-${c.name}-${p.page}': p,
        for (final id in ['RUF', _long])
          for (final all in [false, true])
            for (final p in StatsPicture.list(
              _stats([
                _played('a', home: 'OJO', away: id, [
                  for (var i = 1; i <= 14; i++)
                    for (var n = 0; n < (i == 9 ? 12 : 1); n++) _goal('$id$i'),
                ]),
              ]),
              category: StatCategory.goals,
              teams: false,
              side: StatSide.u15,
              comp: StatComp.all,
              season: season,
              size: size,
              all: all,
              own: id,
            ))
              'own-many-$id-$all-${p.page}': p,
        // The longest badge beside the longest words
        'juvenile': StatsPicture.list(
          s,
          category: StatCategory.goals,
          teams: false,
          side: StatSide.u15,
          comp: StatComp.all,
          season: season,
          size: size,
        ).single,
        'facts': StatsPicture.matchday(
          s,
          round: 6,
          side: side,
          comp: comp,
          season: season,
          size: size,
        ),
        for (final p in StatsPicture.fixtures(
          _stats([], others: long),
          round: 8,
          side: side,
          comp: comp,
          season: season,
          size: size,
        ))
          'fixtures-${p.page}': p,
      };
      for (final MapEntry(:key, value: p) in all.entries) {
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: RepaintBoundary(
              key: const ValueKey('picture'),
              child: Material(child: StatsPictureView(p)),
            ),
          ),
        );
        final error = tester.takeException();
        expect(error, isNull, reason: '$key: $error');
        if (const {
          'goals-players',
          'goals-players-all-2',
          'cards-players',
          'cards-teams',
          'cleanSheets-players',
          'penalties-players',
          'general',
          'our-season',
          'our-players-1',
          'own-cards-1',
          'own-goals-1',
          'own-many-RSA-false-1',
          'own-many-RUF-true-2',
          'juvenile',
          'facts',
          'fixtures-1',
        }.contains(key)) {
          await tester.runAsync(
            () => Future.wait([
              for (final i in [
                StatsPictureView.logo,
                StatsPictureView.signature,
              ])
                precacheImage(i, tester.element(find.byType(StatsPictureView))),
            ]),
          );
          await tester.pump();
          await _picture(tester, 'pic-${size.name}-$key');
        }
      }
    });
  }

  testWidgets('it opens on what the page shows; all names, a story', (
    tester,
  ) async {
    final out = _FakeOut();
    await _pump(tester, size: const Size(375, 667), out: out);
    await _pick(tester, StatCategory.goals);
    await _openShare(tester);
    await _picture(tester, 'share-goals');
    expect(find.text('Goals, players'), findsOneWidget);
    await _press(tester, find.textContaining(RegExp(r'^All \d')));
    await _made(tester);
    await _press(tester, find.text('Story'));
    await _made(tester);
    final n = StatsPicture.listLength(
      _stats(_season.played),
      category: StatCategory.goals,
      teams: false,
      size: PictureSize.story,
    );
    // On the picture and under it
    expect(find.text('1 of ${n.pages}'), findsNWidgets(2));
    await _press(tester, find.byTooltip('Next picture'));
    expect(find.text('2 of ${n.pages}'), findsNWidgets(2));
    await _picture(tester, 'share-goals-all');
    await _press(tester, find.text('Share ${n.pages} pictures'));
    expect(out.sent, hasLength(n.pages));
    final size = ByteData.sublistView(out.sent.first.$3);
    expect((size.getUint32(16), size.getUint32(20)), (1080, 1920));
    // Each one is another picture
    expect({for (final s in out.sent) s.$3.length}.length, greaterThan(1));
    expect({for (final s in out.sent) s.$2}, hasLength(n.pages));

    await _press(tester, find.text('Download'));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(out.sent.where((s) => s.$1 == 'save'), hasLength(n.pages));
    expect(find.text('Saved. Look in your downloads.'), findsOneWidget);
  });

  testWidgets('before the first report: the coming fixtures', (tester) async {
    final out = _FakeOut();
    await _pump(tester, played: [], out: out);
    await _openShare(tester);
    expect(find.text('Coming fixtures'), findsOneWidget);
    expect(find.textContaining('Matchday 7 · '), findsOneWidget);
    await _picture(tester, 'share-fixtures');
    await _press(tester, find.text('Share 2 pictures'));
    expect(out.sent, hasLength(2));
    expect(out.sent.first.$2, contains('fixtures-matchday-7'));
  });

  testWidgets('nothing approved yet: nothing to share', (tester) async {
    await _pump(tester, played: [], others: []);
    final button = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.share_rounded),
        matching: find.byType(IconButton),
      ),
    );
    expect(button.onPressed, isNull);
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

  testWidgets("Overview, Players: each one's own photo, not the crest", (
    tester,
  ) async {
    await _pump(tester, size: const Size(390, 2700), players: _everyone());
    final stats = _stats(_season.played);
    expect(
      [
        for (final p in tester.widgetList<StatPhoto>(find.byType(StatPhoto)))
          p.url,
      ],
      [
        for (final c in [
          StatCategory.goals,
          StatCategory.assists,
          StatCategory.cards,
        ])
          for (final r in stats.ranking(c).take(3))
            'https://photo/${r.playerId}',
      ],
    );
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
    expect(find.text('assists'), findsOneWidget);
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

  // The list starts high on the page, so the second 12 are asked for at once
  testWidgets('12 names at a time while scrolling, down to the end', (
    tester,
  ) async {
    await _pump(tester);
    await _pick(tester, StatCategory.goals);
    final everyone = _stats(_season.played).ranking(StatCategory.goals).length;
    expect(everyone, greaterThan(24));
    expect(find.text('${everyone - 24} more while you scroll'), findsOneWidget);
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
    expect(find.textContaining('while you scroll'), findsNothing);
    expect(find.textContaining(' shown'), findsOneWidget);
  });

  testWidgets('search keeps the place; an unknown name says so', (
    tester,
  ) async {
    await _pump(tester);
    await _pick(tester, StatCategory.goals);
    final field = find.byKey(const ValueKey('statSearch'));
    expect(field, findsNothing);
    await _openSearch(tester);
    expect(find.byKey(const ValueKey('statDropdown')), findsNothing);
    await tester.enterText(field, 'potsin');
    await tester.pumpAndSettle();
    final found = searchRows(
      _stats(_season.played).ranking(StatCategory.goals),
      'potsin',
    );
    expect(find.text('All ${found.length} shown'), findsOneWidget);
    expect(find.text('Potsin United'), findsNWidgets(found.length));
    await _picture(tester, 'search');
    expect(find.text('${found.first.place}'), findsWidgets);
    await tester.enterText(field, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No match for “zzz”'), findsOneWidget);
    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(find.byKey(const ValueKey('statDropdown')), findsOneWidget);
    expect(find.textContaining('while you scroll'), findsOneWidget);
  });

  testWidgets('Overview: the search finds a team and all its numbers', (
    tester,
  ) async {
    await _pump(tester, size: const Size(375, 667));
    await _openSearch(tester);
    expect(find.text('Find a player or team'), findsOneWidget);
    expect(
      tester.getSize(find.byType(StatsSearchField)).height,
      StatsSearchButton.size,
      reason: 'nothing under it moves',
    );
    expect(find.text('Matches'), findsOneWidget, reason: 'nothing typed yet');
    await tester.enterText(find.byKey(const ValueKey('statSearch')), 'POTSIN');
    await tester.pumpAndSettle();
    _noError(tester);
    expect(find.text('Matches'), findsNothing);
    expect(find.text('Team'), findsOneWidget);
    final stats = _stats(_season.played);
    final found = searchSums(stats.everybody, 'potsin');
    final team = found.first;
    expect(team.row.playerId, isNull);
    for (final c in StatSum.counted) {
      final row = stats
          .ranking(c, teams: true)
          .where((r) => r.team.id == team.row.team.id)
          .firstOrNull;
      expect(team.numbers[c] ?? 0, row?.count ?? 0, reason: c.label);
    }
    await _picture(tester, 'overview-search');
    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.text('Matches'), findsOneWidget);
  });

  testWidgets('iPhone 8: at least 6 names before scrolling', (tester) async {
    await _pump(tester, size: const Size(375, 667 - 65));
    await _pick(tester, StatCategory.goals);
    await _picture(tester, 'iphone8-goals');
    final side = tester.getSize(find.byKey(const ValueKey('sideDropdown')));
    expect(side, tester.getSize(find.byKey(const ValueKey('compDropdown'))));
    expect(side.height, greaterThanOrEqualTo(42));
    final rows = _stats(_season.played).ranking(StatCategory.goals);
    final page = find.byType(SingleChildScrollView).first;
    // The sixth line of the list ends above the tabs
    final first = tester
        .getTopLeft(find.text(shortName(rows.first.playerName!)).first)
        .dy;
    expect(first + 5 * 52 + 40, lessThan(tester.getBottomLeft(page).dy));
  });

  testWidgets('a filter with nothing in it says why', (tester) async {
    await _pump(tester);
    await _filter(tester, 'comp-cup');
    expect(find.text('No Cup matches yet'), findsOneWidget);
    await _filter(tester, 'side-u15');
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
    await _picture(tester, 'laptop-goals');
    // All on one line, the search too
    await _openSearch(tester);
    expect(find.text('Find in Goals'), findsOneWidget);
    expect(find.byKey(const ValueKey('statDropdown')), findsOneWidget);
    expect(
      tester.getCenter(find.byKey(const ValueKey('statSearch'))).dy,
      closeTo(
        tester.getCenter(find.byKey(const ValueKey('sideDropdown'))).dy,
        3,
      ),
    );
    await _picture(tester, 'laptop-search');
  });

  testWidgets('a team: own photos, own rows lit, no Share, ← to its Home', (
    tester,
  ) async {
    await _pump(
      tester,
      role: UserRole.teamAdmin,
      at: Routes.teamHome,
      players: _everyone(),
      size: const Size(390, 1600),
    );
    await _picture(tester, 'entry-team');
    await _press(tester, find.text('Whole league'));
    expect(find.text('Season stats'), findsOneWidget);
    expect(find.byTooltip('Share a picture'), findsNothing);
    await _pick(tester, StatCategory.goals);
    for (final row in tester.widgetList<StatPhoto>(find.byType(StatPhoto))) {
      expect(row.url, anyOf(isNull, startsWith('https://photo/RUF')));
    }
    expect(
      tester
          .widgetList<StatPhoto>(find.byType(StatPhoto))
          .where((p) => p.url != null),
      isNotEmpty,
    );
    await _picture(tester, 'team-goals');
    await _press(tester, find.byTooltip('Back'));
    expect(find.text('Whole league'), findsOneWidget);
  });

  testWidgets('My team: numbers, sort, own sides, and only its own pictures', (
    tester,
  ) async {
    final out = _FakeOut();
    await _pump(
      tester,
      role: UserRole.teamAdmin,
      at: Routes.teamHome,
      players: _everyone(),
      out: out,
      size: const Size(390, 1400),
    );
    await _press(tester, find.text('My team'));
    final team = _stats(_season.played).teamSeason('RUF')!;
    expect(find.text('Royal Unique FC'), findsOneWidget);
    expect(find.text(team.record), findsOneWidget);
    await _picture(tester, 'my-team');

    List<String> order() => [
      for (final p in tester.widgetList<StatPhoto>(find.byType(StatPhoto)))
        p.name,
    ];
    expect(order(), [for (final p in team.players()) p.name]);
    await _tapKey(tester, 'sort-yellow');
    expect(order(), [
      for (final p in team.players(StatCategory.yellow)) p.name,
    ]);
    await _tapKey(tester, 'sort-cleanSheets');
    expect(order(), [
      for (final p in team.players(StatCategory.cleanSheets)) p.name,
    ]);
    await _picture(tester, 'my-team-clean-sheets');
    await _tapKey(tester, 'sort-yellow');

    // Only the sides it has
    await _tapKey(tester, 'sideDropdown');
    expect(find.byKey(const ValueKey('side-u15')), findsOneWidget);
    expect(find.byKey(const ValueKey('side-u13')), findsNothing);
    await _tapKey(tester, 'side-u15');
    expect(find.text('No matches yet'), findsOneWidget);
    await _picture(tester, 'my-team-none');
    await _tapKey(tester, 'sideDropdown');
    await _tapKey(tester, 'side-division');

    await _openShare(tester);
    await _picture(tester, 'my-team-share');
    await _tapKey(tester, 'pictureKind');
    for (final k in PictureKind.values) {
      expect(
        find.byKey(ValueKey('picture-${k.name}')),
        k == PictureKind.ourSeason || k == PictureKind.ourPlayers
            ? findsOneWidget
            : findsNothing,
      );
    }
    final lists = {
      for (final (c, _) in StatsPicture.ownLists(_stats(_season.played), 'RUF'))
        c,
    };
    for (final c in StatCategory.values) {
      expect(
        find.byKey(ValueKey('picture-our-${c.name}')),
        lists.contains(c) ? findsOneWidget : findsNothing,
      );
    }
    await _picture(tester, 'my-team-share-menu');
    await _tapKey(tester, 'picture-ourPlayers');
    await _made(tester);
    await _press(tester, find.text('Download'));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(out.sent.first.$2, startsWith('gedfa-royal-unique-fc-players'));
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await _tapKey(tester, 'myTeamOrLeague');
    expect(find.byKey(const ValueKey('statDropdown')), findsOneWidget);
    await _press(tester, find.byTooltip('Back'));
    expect(find.text('Whole league'), findsOneWidget);
  });

  for (final (size, text) in [
    (const Size(375, 667), 1.0),
    (const Size(320, 640), 1.5),
    (const Size(860, 900), 1.0),
    (const Size(1366, 900), 1.0),
  ]) {
    testWidgets('My team, five columns, long names: ${size.width}, $text', (
      tester,
    ) async {
      final (f, r) = _played('a', [
        for (var i = 0; i < 12; i++) _goal('RUF9', kind: GoalKind.header),
        _goal('RUF8', assist: 'RUF7'),
        _card('RUF', 'RUF6'),
      ]);
      const long = {
        'RUF9': 'Emmanuel Kwabena Boateng-Asante',
        'RUF8': 'Christopher Nii Lante Quaye',
      };
      final squad = r.squads['RUF']!;
      final named = MatchReport(
        fixtureId: r.fixtureId,
        homeId: r.homeId,
        awayId: r.awayId,
        events: r.events,
        end: r.end,
        squads: {
          ...r.squads,
          'RUF': ReportSquad(
            officials: squad.officials,
            players: [
              for (final p in squad.players)
                ReportPlayer(
                  id: p.id,
                  name: long[p.id] ?? p.name,
                  number: p.number,
                  starter: p.starter,
                  goalkeeper: p.goalkeeper,
                ),
            ],
          ),
        },
      );
      await _pump(
        tester,
        role: UserRole.teamAdmin,
        at: '${Routes.teamHome}/stats?view=mine',
        size: size,
        text: text,
        played: [(f, named)],
        others: [],
      );
      _noError(tester);
      for (final c in TeamPlayer.columns) {
        final sign = find.byKey(ValueKey('sort-${c.name}'));
        await tester.ensureVisible(sign);
        final box = tester.getSize(sign);
        expect(box.height, 44);
        expect(box.width, size.width > 1000 ? 58 : greaterThanOrEqualTo(30));
      }
      final row = find.byKey(const ValueKey('my-RUF9'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await _picture(tester, 'my-team-long-${size.width.toInt()}');
      if (text == 1) {
        // The whole name can be read
        final name = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text('Emmanuel Kwabena Boateng-Asante'),
            matching: find.byType(RichText),
          ),
        );
        expect(name.didExceedMaxLines, isFalse);
      }
    });
  }

  testWidgets('a referee: the photos of the face check, nothing to share', (
    tester,
  ) async {
    await _pump(
      tester,
      role: UserRole.referee,
      at: Routes.referee,
      players: _everyone(),
      size: const Size(390, 2700),
    );
    await _picture(tester, 'entry-referee');
    await _press(tester, find.text('Season stats'));
    expect(find.byTooltip('Share a picture'), findsNothing);
    expect(find.byKey(const ValueKey('myTeamOrLeague')), findsNothing);
    expect(
      tester
          .widgetList<StatPhoto>(find.byType(StatPhoto))
          .every((p) => p.url != null),
      isTrue,
    );
    await _picture(tester, 'referee-overview');
    await _press(tester, find.byTooltip('Back'));
    expect(find.text('Whole league'), findsNothing);
    expect(find.byType(SeasonStatsEntry), findsOneWidget);
  });

  for (final (name, size, text) in [
    ('320', const Size(320, 640), 1.0),
    ('375-large-text', const Size(375, 700), 1.6),
    ('laptop', const Size(1280, 800), 1.0),
  ]) {
    testWidgets('My team and its entry fit, dark: $name', (tester) async {
      await _pump(
        tester,
        role: UserRole.teamAdmin,
        at: Routes.teamHome,
        size: size,
        text: text,
        look: Brightness.dark,
      );
      await _picture(tester, '$name-dark-entry');
      await _press(tester, find.text('My team'));
      await _picture(tester, '$name-dark-my-team');
      await _tapKey(tester, 'myTeamOrLeague');
      await _pick(tester, StatCategory.goals);
      await _picture(tester, '$name-dark-team-goals');
    });
  }

  for (final (name, size, text) in [
    ('320', const Size(320, 640), 1.0),
    ('375-large-text', const Size(375, 700), 1.6),
    ('tablet', const Size(768, 1000), 1.0),
    ('small-laptop', const Size(860, 640), 1.3),
  ]) {
    testWidgets('nothing overflows, dark: $name', (tester) async {
      await _pump(tester, size: size, text: text, look: Brightness.dark);
      await _picture(tester, '$name-dark');
      await _openShare(tester);
      await _picture(tester, '$name-dark-share');
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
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
        await _openSearch(tester);
        await tester.enterText(
          find.byKey(const ValueKey('statSearch')),
          'united',
        );
        await tester.pumpAndSettle();
        _noError(tester);
        await tester.tap(find.byTooltip('Close search'));
        await tester.pumpAndSettle();
      }
    });
  }
}
