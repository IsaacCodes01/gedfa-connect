// MT-e (mockup MT4, Competitions): the summary card, one card per league
// with its matchday bar, the cups and galas (a Gala shows its day), the
// light-gold card of a postpone that stopped, the empty picture.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/cup.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/postpone_job.dart';
import 'package:gedfa_connect/features/fixtures/presentation/competitions_screen.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/screening/presentation/widgets/date_block.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';

FixtureSide _side(String id) =>
    FixtureSide(id: id, name: id, shortName: id, colour: Colors.blue);

KitChoice _kit(KitSlot slot) => KitChoice(
  slot: slot,
  kit: const Kit(
    primary: Colors.red,
    shorts: Colors.white,
    socks: Colors.white,
  ),
  raw: const {},
);

/// Thursday 7 Jan 2027: matchday 5 of the Division is next.
final _now = DateTime(2027, 1, 7, 10);

Fixture _match(
  String id,
  String home,
  String away,
  int round,
  DateTime? at, {
  FixtureStatus status = FixtureStatus.scheduled,
  Competition category = Competition.division,
  AgeGroup? ageGroup,
}) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: '2026-27_${category.name}-league',
  category: category,
  ageGroup: ageGroup,
  round: round,
  home: _side(home),
  away: _side(away),
  kits: MatchKits(
    home: _kit(KitSlot.home),
    away: _kit(KitSlot.away),
    homeGk: _kit(KitSlot.goalkeeper),
    awayGk: _kit(KitSlot.goalkeeper),
  ),
  kickoffAt: at,
  venue: 'Park',
  status: status,
);

DateTime _week(int round, DateTime first) =>
    first.add(Duration(days: 7 * (round - 1)));

final _fixtures = [
  // 18 matchdays from Sat 12 Dec, home and away
  for (var r = 1; r <= 18; r++) ...[
    _match(
      'd$r',
      't${r % 5}',
      't${(r + 1) % 5}',
      r,
      _week(r, DateTime(2026, 12, 12, 15)),
    ),
    _match(
      'e$r',
      't${(r + 1) % 5}',
      't${r % 5}',
      r,
      _week(r, DateTime(2026, 12, 12, 15)),
    ),
  ],
  _match('p', 't1', 't2', 4, null, status: FixtureStatus.postponed),
  for (var r = 1; r <= 10; r++)
    _match(
      'j$r',
      'a${r % 3}',
      'b${r % 3}',
      r,
      _week(r, DateTime(2026, 12, 26, 9)),
      category: Competition.juvenile,
      ageGroup: r.isEven ? AgeGroup.u13 : AgeGroup.u17,
    ),
];

final _cups = [
  Cup(
    id: 'c',
    season: '2026-27',
    kind: CupKind.cup,
    name: 'GEDFA Cup',
    who: CupWho.division,
    entries: [
      for (var i = 0; i < 10; i++)
        CupEntry(teamId: 't$i', category: Competition.division),
    ],
    format: CupFormat.knockout,
    legs: 1,
    level: LevelRule.penalties,
    bracketFrom: 8,
    seeded: false,
    stage: CupStage.notDrawn,
  ),
  Cup(
    id: 'g',
    season: '2026-27',
    kind: CupKind.gala,
    name: 'Independence Gala',
    who: CupWho.division,
    entries: [
      for (var i = 0; i < 6; i++)
        CupEntry(teamId: 't$i', category: Competition.division),
    ],
    format: CupFormat.knockout,
    legs: 1,
    level: LevelRule.penalties,
    bracketFrom: 0,
    seeded: false,
    stage: CupStage.notDrawn,
    gala: GalaSettings(
      ground: 'Apam Park',
      firstDay: DateTime(2027, 3, 6),
      lastDay: DateTime(2027, 3, 6),
      kickoffHour: 9,
      kickoffMinute: 0,
      gapMinutes: 90,
    ),
  ),
];

final _job = PostponeJob(
  competitionId: '2026-27_division-league',
  season: '2026-27',
  category: Competition.division,
  name: 'Division League',
  days: 14,
  reason: 'Congress',
  moves: [
    for (var i = 0; i < 90; i++)
      PostponeMove(
        id: 'x$i',
        from: DateTime(2027, 1, 9),
        to: DateTime(2027, 1, 23),
      ),
  ],
  done: {for (var i = 0; i < 42; i++) 'x$i'},
  byName: 'Ama Owusu',
  startedAt: DateTime(2027, 1, 6),
);

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(360, 2000),
  Brightness brightness = Brightness.light,
  bool empty = false,
  bool stopped = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        seasonFixturesProvider.overrideWith(
          (ref) => Stream.value(empty ? const [] : _fixtures),
        ),
        seasonCupsProvider.overrideWith(
          (ref) => Stream.value(empty ? const [] : _cups),
        ),
        postponeJobsProvider.overrideWith(
          (ref) =>
              Stream.value(stopped ? {_job.competitionId: _job} : const {}),
        ),
      ],
      child: MaterialApp(
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        home: CompetitionsScreen(now: _now),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    for (final width in [320.0, 1280.0]) {
      testWidgets('fits, $width wide, $brightness', (tester) async {
        await _pump(
          tester,
          size: Size(width, 2000),
          brightness: brightness,
          stopped: true,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the summary card counts the competitions', (tester) async {
    await _pump(tester);
    expect(find.text('Season 2026/27'), findsWidgets);
    expect(
      find.textContaining('4 competitions', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('leagues'), findsOneWidget);
    expect(find.text('to draw'), findsOneWidget);
    expect(find.text('New cup or Gala'), findsOneWidget);
  });

  testWidgets('league cards: matchday bar and tags', (tester) async {
    await _pump(tester);
    expect(find.text('5 teams · home and away'), findsOneWidget);
    expect(
      find.textContaining('Matchday 5 of 18', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('22%'), findsOneWidget);
    expect(find.text('1 postponed'), findsOneWidget);
    expect(find.text('Next: Sat 9 Jan'), findsNWidgets(2));
    // Juvenile: the age groups that have matches, violet (HT3)
    expect(find.text('6 clubs'), findsOneWidget);
    expect(find.text('U13'), findsOneWidget);
    expect(find.text('U15'), findsNothing);
    expect(find.text('U17'), findsOneWidget);
    expect(
      find.textContaining('Matchday 3 of 10', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('cups: Draw tags, a Gala shows its day', (tester) async {
    await _pump(tester);
    expect(find.text('Knockout · 10 teams · not drawn yet'), findsOneWidget);
    expect(find.text('Gala · 6 teams · Apam Park'), findsOneWidget);
    expect(find.text('Draw'), findsNWidgets(2));
    expect(find.byType(DateBlock), findsOneWidget);
    expect(find.text('MAR'), findsOneWidget);
  });

  testWidgets('a postpone that stopped: progress and Finish', (tester) async {
    await _pump(tester, stopped: true);
    expect(find.text('Division League postpone stopped'), findsOneWidget);
    expect(
      find.textContaining('42 of 90 matches moved 2 weeks later'),
      findsOneWidget,
    );
    expect(find.text('Finish'), findsOneWidget);
    expect(find.textContaining('postponing: 42 of 90 moved'), findsOneWidget);
  });

  testWidgets('nothing yet: Make the season, and the cups picture', (
    tester,
  ) async {
    await _pump(tester, empty: true);
    expect(find.text('Make the season'), findsNWidgets(2));
    expect(find.byType(EmptyArt), findsOneWidget);
    expect(find.text('No cups or Gala yet'), findsOneWidget);
    expect(find.text('to draw'), findsNothing);
  });
}
