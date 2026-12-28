import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/season_maker.dart';
import 'package:gedfa_connect/features/fixtures/domain/season_plan.dart';
import 'package:gedfa_connect/features/fixtures/domain/cup.dart';
import 'package:gedfa_connect/features/fixtures/domain/cup_changes.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/fixtures/domain/postpone_job.dart';
import 'package:gedfa_connect/features/fixtures/presentation/competitions_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/cup_form_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/cup_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/fa_fixtures_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/match_details_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/season_draft_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/season_setup_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/team_fixtures_screen.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/next_match_hero.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/presentation/appoint_round_screen.dart';
import 'package:gedfa_connect/features/people/data/people_repository.dart';
import 'package:gedfa_connect/features/people/domain/member.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/glance_tiles.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';

KitChoice _kit(KitSlot slot, Color c) => KitChoice(
  slot: slot,
  kit: Kit(primary: c, shorts: Colors.white, socks: c),
  raw: const {},
);

FixtureSide _side(String id, String name, String short, Color c) =>
    FixtureSide(id: id, name: name, shortName: short, colour: c);

final _aps = _side(
  'aps',
  'Apam Stars Football Club',
  'APS',
  const Color(0xFF7A1F2B),
);
final _gry = _side('gry', 'Gomoa Royals', 'GRY', const Color(0xFF1259A8));

final _officials = {
  'm1': const MatchOfficials(
    fixtureId: 'm1',
    places: {
      OfficialPlace.referee: AppointedOfficial(uid: 'r1', name: 'Kwame Addo'),
      OfficialPlace.commissioner: AppointedOfficial(
        uid: 'f1',
        name: 'Kwesi Arthur',
      ),
    },
  ),
};

Fixture _match(
  String id, {
  int round = 4,
  Duration from = const Duration(days: 2, hours: 3),
  FixtureStatus status = FixtureStatus.scheduled,
  Competition category = Competition.division,
  AgeGroup? group,
  String? note,
  bool atHome = true,
  MatchResult? result,
}) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: '2026-27_${category.name}-league',
  category: category,
  ageGroup: group,
  round: round,
  home: atHome ? _aps : _gry,
  away: atHome ? _gry : _aps,
  result: result,
  kits: MatchKits(
    home: _kit(KitSlot.home, const Color(0xFF7A1F2B)),
    away: _kit(KitSlot.away, Colors.white),
    homeGk: _kit(KitSlot.goalkeeper, const Color(0xFFFFD100)),
    awayGk: _kit(KitSlot.goalkeeper, const Color(0xFF009A44)),
  ),
  kickoffAt: status == FixtureStatus.postponed && note != null
      ? null
      : DateTime.now().add(from),
  venue: 'Apam Park, Apam Junction',
  status: status,
  note: note,
);

/// 18 Division teams for the season screens, two of them sharing a ground.
final _teams = [
  for (var i = 0; i < 18; i++)
    MatchTeam(
      side: _side(
        't$i',
        'Team number $i Football Club',
        'T$i',
        const Color(0xFF1259A8),
      ),
      rawKits: const {},
      kits: {
        KitSlot.home: Kit(
          primary: i.isEven ? Colors.red : Colors.blue,
          shorts: Colors.white,
          socks: Colors.white,
        ),
        KitSlot.away: const Kit(
          primary: Colors.white,
          shorts: Colors.black,
          socks: Colors.white,
        ),
        KitSlot.goalkeeper: const Kit(
          primary: Color(0xFFFFD100),
          shorts: Colors.black,
          socks: Colors.black,
        ),
      },
      homeGround: i < 2 ? 'Apam Park' : 'Ground $i',
    ),
];

/// A real draft of those 18 teams (home and away: 34 matchdays).
class _FakeMaker extends SeasonMaker {
  @override
  SeasonSession? build() => SeasonSession(
    category: Competition.division,
    group: null,
    teams: _teams,
    firstRound: 1,
    settings: SeasonSettings(
      firstDay: DateTime(2026, 11, 14),
      homeAndAway: true,
      sundayToo: true,
      kickoffHour: 15,
      kickoffMinute: 0,
    ),
    draft: planSeason(
      teams: [
        for (final t in _teams)
          PlanTeam(id: t.side.id, name: t.side.name, ground: t.homeGround),
      ],
      settings: SeasonSettings(
        firstDay: DateTime(2026, 11, 14),
        homeAndAway: true,
        sundayToo: true,
        kickoffHour: 15,
        kickoffMinute: 0,
      ),
    ),
  );
}

final _fixtures = [
  _match('m1'),
  _match('m2', from: const Duration(days: 9)),
  _match('m3', round: 3, from: const Duration(days: -7)),
  _match('m4', status: FixtureStatus.postponed, note: 'Pitch waterlogged'),
  _match('m5', status: FixtureStatus.cancelled, note: 'Club withdrew'),
  _match('j1', category: Competition.juvenile, group: AgeGroup.u17),
];

/// A cup and a gala for Competitions (C1).
final _cups = [
  Cup(
    id: 'c1',
    season: '2026-27',
    kind: CupKind.cup,
    name: 'GEDFA Cup 2026/27',
    who: CupWho.division,
    entries: [
      for (final t in _teams)
        CupEntry(teamId: t.side.id, category: Competition.division),
    ],
    format: CupFormat.knockout,
    legs: 2,
    level: LevelRule.penalties,
    bracketFrom: 8,
    seeded: false,
    stage: CupStage.notDrawn,
  ),
  Cup(
    id: 'g1',
    season: '2026-27',
    kind: CupKind.gala,
    name: 'Pre-season Gala with a very long name',
    who: CupWho.open,
    ageGroup: AgeGroup.u17,
    entries: [
      for (final t in _teams.take(12))
        CupEntry(teamId: t.side.id, category: Competition.division),
    ],
    format: CupFormat.knockout,
    legs: 1,
    level: LevelRule.penalties,
    bracketFrom: 0,
    seeded: false,
    stage: CupStage.notDrawn,
    gala: GalaSettings(
      ground: 'Apam Park',
      firstDay: DateTime(2026, 8, 29),
      lastDay: DateTime(2026, 8, 30),
      kickoffHour: 9,
      kickoffMinute: 0,
      gapMinutes: 90,
    ),
  ),
];

/// `FIXTURES_OUT=<folder>` saves what is on the screen.
Future<void> _picture(WidgetTester tester, String name) async {
  final folder = Platform.environment['FIXTURES_OUT'];
  if (folder == null) return;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(
      Offset.zero & tester.view.physicalSize,
      pixelRatio: 2,
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen,
  Size size,
  Brightness brightness, {
  double textScale = 1,
  Map<String, PostponeJob> jobs = const {},
  List<Fixture>? mine,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // The team's Division | Juvenile switch is kept on the phone (TDc)
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
        sharedPreferencesProvider.overrideWithValue(prefs),
        seasonFixturesProvider.overrideWith((ref) => Stream.value(_fixtures)),
        myTeamSheetsProvider.overrideWith((ref) => Stream.value(const {})),
        // The team's sheet for m1 is saved (3.1c: View and Change)
        teamSheetProvider.overrideWith(
          (ref, key) => Stream.value(
            key.$1 == 'm1' && key.$2 == 'aps'
                ? TeamSheet(
                    fixtureId: 'm1',
                    teamId: 'aps',
                    category: Competition.division,
                    starters: const ['a', 'b', 'c', 'd', 'e', 'f', 'g'],
                    savedAt: DateTime(2026, 11, 10, 16, 12),
                  )
                : null,
          ),
        ),
        myFixturesProvider.overrideWith(
          (ref) => Stream.value(mine ?? _fixtures),
        ),
        // Officials (3.5a): m1 has its referee and commissioner
        matchOfficialsProvider.overrideWith(
          (ref, id) =>
              Stream.value(_officials[id] ?? MatchOfficials(fixtureId: id)),
        ),
        seasonOfficialsProvider.overrideWith((ref) => Stream.value(_officials)),
        membersProvider.overrideWith(
          (ref) => Stream.value(const [
            Member(
              uid: 'r1',
              role: UserRole.referee,
              name: 'Kwame Addo',
              email: 'a@x.com',
            ),
            Member(
              uid: 'r2',
              role: UserRole.referee,
              name: 'Esi Owusu',
              email: 'e@x.com',
            ),
            Member(
              uid: 'f1',
              role: UserRole.faAdmin,
              name: 'Kwesi Arthur',
              email: 'k@x.com',
            ),
          ]),
        ),
        appUserProvider.overrideWith(
          (ref) =>
              Stream.value(const AppUser(uid: 'u', role: null, teamId: 'aps')),
        ),
        myTeamProvider.overrideWith(
          (ref) => Stream.value(
            const Team(
              id: 'aps',
              name: 'Apam Stars Football Club',
              shortName: 'APS',
              town: 'Apam',
              categories: {Competition.division, Competition.juvenile},
              adminUids: ['u'],
            ),
          ),
        ),
        unreadCountProvider.overrideWithValue(2),
        seasonMakerProvider.overrideWith(_FakeMaker.new),
        fixtureProvider.overrideWith(
          (ref, id) => Stream.value(_fixtures.firstWhere((f) => f.id == id)),
        ),
        fixtureHistoryProvider.overrideWith(
          (ref, id) => Stream.value([
            (
              what: 'Kick-off: Sat 14 Nov, 3:00 pm → Sun 15 Nov, 4:00 pm',
              reason: 'The home ground is booked for a funeral on Saturday',
              at: DateTime(2026, 11, 8, 10, 30),
            ),
            (what: 'Match added', reason: null, at: DateTime(2026, 11, 1)),
          ]),
        ),
        seasonTeamsProvider.overrideWith((ref, _) async => _teams),
        seasonCupsProvider.overrideWith((ref) => Stream.value(_cups)),
        cupProvider.overrideWith(
          (ref, id) => Stream.value(_cups.firstWhere((c) => c.id == id)),
        ),
        cupHistoryProvider.overrideWith(
          (ref, id) => Stream.value([
            CupHistoryLine(
              id: 'h2',
              text: 'Each round: one match → home and away',
              byName: 'Kofi Mensah',
              at: DateTime(2026, 11, 8, 18, 12),
            ),
            CupHistoryLine(
              id: 'h1',
              text: 'Cup made',
              byName: 'Kofi Mensah',
              at: DateTime(2026, 11, 8, 17, 40),
            ),
          ]),
        ),
        savedDraftProvider.overrideWith((ref, _) => Stream.value(null)),
        postponeJobsProvider.overrideWith((ref) => Stream.value(jobs)),
        allTeamsProvider.overrideWith((ref) => Stream.value(const <Team>[])),
        myAudienceProvider.overrideWithValue('team:aps'),
      ],
      child: MaterialApp(
        // The app's own theme: its full-width buttons once broke a row
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: screen,
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    final error = tester.takeException();
    expect(
      error,
      isNull,
      reason:
          'frame $i: ${error is FlutterError ? error.toStringDeep() : error}',
    );
  }
}

void main() {
  test('MT-j: time to kick-off', () {
    final k = DateTime(2026, 12, 21, 15);
    expect(timeToKickoff(k, DateTime(2026, 12, 21, 11, 40)), '3 h 20 min');
    expect(timeToKickoff(k, DateTime(2026, 12, 21, 14, 15)), '45 min');
  });

  // MT-j (MT6): on match day the hero counts down and the sheet box says
  // when it locks; the away team sees AWAY and its away kit.
  for (final brightness in Brightness.values) {
    testWidgets('MT-j: next match on match day, away, $brightness', (
      tester,
    ) async {
      final t = DateTime.now();
      final kickoff = DateTime(t.year, t.month, t.day + 1, 15);
      final f = _match('md', from: kickoff.difference(t));
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark
              ? AppTheme.dark()
              : AppTheme.light(),
          home: Scaffold(
            body: NextMatchHero(
              fixture: f,
              teamId: 'gry',
              now: kickoff.subtract(const Duration(hours: 3, minutes: 20)),
              onSheet: () {},
            ),
          ),
        ),
      );
      expect(find.textContaining('Match day today'), findsOneWidget);
      expect(find.text('3 h 20 min'), findsOneWidget);
      expect(find.text('AWAY'), findsOneWidget);
      expect(find.text('away kit'), findsOneWidget);
      expect(find.text('sheet locks ›'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final brightness in Brightness.values) {
    for (final width in [360.0, 1280.0]) {
      testWidgets('FA Fixtures tab, $width wide, $brightness', (tester) async {
        await _pump(
          tester,
          const FaFixturesScreen(),
          Size(width, 2400),
          brightness,
        );
        expect(find.text('Matchday 4'), findsOneWidget);
        // MT-f: the postponed matches have their own list
        await tester.tap(find.byKey(const ValueKey('listPill')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('list-off')));
        await tester.pumpAndSettle();
        expect(find.text('Postponed'), findsWidgets);
        expect(tester.takeException(), isNull);
      });

      testWidgets('team Fixtures tab, $width wide, $brightness', (
        tester,
      ) async {
        await _pump(
          tester,
          const TeamFixturesScreen(),
          Size(width, 2400),
          brightness,
        );
        // MT-j (MT6): the next match card, its sheet box, Home / Away pills
        expect(find.byKey(const ValueKey('nextMatch')), findsOneWidget);
        expect(find.textContaining('Next match ·'), findsOneWidget);
        expect(find.byKey(const ValueKey('heroSheet')), findsOneWidget);
        expect(find.text('HOME'), findsWidgets);
        // S11d: a club learns the referee 24 h before (m2 is in 9 days)
        expect(find.text('Referee named the day before'), findsWidgets);
        // MT-g: Results, with the last results as circles (m3 is played)
        await tester.tap(find.byKey(const ValueKey('listPill')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('list-results')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Last 1', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Result to come'), findsOneWidget);
        expect(find.text('?'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'team Fixtures tab, Calendar (TDc), $width wide, $brightness',
        (tester) async {
          await _pump(
            tester,
            const TeamFixturesScreen(),
            Size(width, 2400),
            brightness,
          );
          await tester.tap(find.byTooltip('Calendar'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byTooltip('Next month'), findsOneWidget);
        },
      );
    }
  }

  for (final brightness in Brightness.values) {
    for (final width in [360.0, 1280.0]) {
      testWidgets('Competitions (C1), $width wide, $brightness', (
        tester,
      ) async {
        await _pump(
          tester,
          const CompetitionsScreen(),
          Size(width, 2400),
          brightness,
        );
        expect(find.text('Division League'), findsOneWidget);
        // m3 is played, m1 and m2 come next; m5 is cancelled
        expect(find.text('2 teams'), findsOneWidget);
        expect(
          find.textContaining('Matchday 4 of 4', findRichText: true),
          findsNWidgets(2),
        );
        expect(find.text('GEDFA Cup 2026/27'), findsOneWidget);
        expect(
          find.textContaining(
            'Open · Division and U17 sides · 12 teams · Apam Park',
          ),
          findsOneWidget,
        );
        expect(find.text('New cup or Gala'), findsOneWidget);
        expect(find.text('CUPS AND GALA'), findsOneWidget);
        // The ⋯ on the Division League (C11)
        await tester.tap(find.byTooltip('More').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Postpone'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Postpone the Division League?'), findsOneWidget);
        expect(
          find.textContaining('weeks off included. All 2 clubs are told.'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Pick the new date', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Why (the clubs see it)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
      testWidgets(
        'Competitions with a stopped postpone (C13, C14), $width wide, $brightness',
        (tester) async {
          final job = PostponeJob(
            competitionId: '2026-27_division-league',
            season: '2026-27',
            category: Competition.division,
            name: 'Division League',
            days: 14,
            reason: "The FA's congress",
            moves: [
              for (var i = 0; i < 306; i++)
                PostponeMove(
                  id: 'x$i',
                  from: DateTime(2026, 12, 5, 15),
                  to: DateTime(2026, 12, 19, 15),
                ),
            ],
            done: {for (var i = 0; i < 42; i++) 'x$i'},
            byName: 'Kofi Mensah',
            startedAt: DateTime(2026, 11, 9, 10, 42),
          );
          await _pump(
            tester,
            const CompetitionsScreen(),
            Size(width, 2400),
            brightness,
            jobs: {job.competitionId: job},
          );
          expect(find.text('Division League postpone stopped'), findsOneWidget);
          expect(
            find.textContaining(
              '42 of 306 matches moved 2 weeks later · started by Kofi Mensah.',
            ),
            findsOneWidget,
          );
          expect(find.text('Finish'), findsOneWidget);
          expect(
            find.text('2 teams · postponing: 42 of 306 moved'),
            findsOneWidget,
          );
          await tester.tap(find.byTooltip('More').first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(
            find.text('Finish the postpone that stopped first'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
      testWidgets('New cup (C2), 18 teams, $width wide, $brightness', (
        tester,
      ) async {
        await _pump(
          tester,
          const CupFormScreen(),
          Size(width, 3000),
          brightness,
        );
        expect(find.text('18 teams'), findsOneWidget);
        expect(find.text('Knockout with a first round'), findsOneWidget);
        expect(find.text('Groups, then knockout'), findsOneWidget);
        expect(
          find.text('Quarter-finals'),
          findsOneWidget,
        ); // bracket fixed from
        expect(find.text('Save and go to the first draw'), findsOneWidget);
      });
      testWidgets('New gala (C2b), $width wide, $brightness', (tester) async {
        await _pump(
          tester,
          const CupFormScreen(),
          Size(width, 3000),
          brightness,
        );
        await tester.tap(find.text('Gala'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('New Gala'), findsOneWidget);
        expect(find.text('= 1 h 30 min'), findsOneWidget);
        expect(find.text('The plan'), findsOneWidget);
        expect(find.text('First round (4 teams, 14 byes)'), findsOneWidget);
        expect(find.text('Save and go to the draw'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final brightness in Brightness.values) {
    for (final width in [360.0, 1280.0]) {
      testWidgets("A cup's page (C7, C8), $width wide, $brightness", (
        tester,
      ) async {
        await _pump(
          tester,
          const CupScreen(cupId: 'c1'),
          Size(width, 2400),
          brightness,
        );
        expect(find.text('Cup · 18 teams · not drawn yet'), findsOneWidget);
        expect(find.text('Ready for the first draw'), findsOneWidget);
        expect(find.text('First round · 2 matches · 14 byes'), findsOneWidget);
        expect(find.text('Knockout with a first round'), findsOneWidget);
        expect(find.text('Home and away; the final one match'), findsOneWidget);
        expect(
          find.text('Bracket fixed from the quarter-finals · no seeding'),
          findsOneWidget,
        );
        expect(
          find.text('Each round: one match → home and away'),
          findsOneWidget,
        );
        expect(find.text('Kofi Mensah · Sun 8 Nov, 5:40 pm'), findsOneWidget);
        await tester.tap(find.byTooltip('More'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Delete the cup'), findsOneWidget);
        expect(
          find.text('Everything goes: matches and history'),
          findsOneWidget,
        );
        // A cup's matches get dates at the draw (3.0c2)
        expect(
          find.text('Once its matches have dates, after the draw'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
      testWidgets("A Gala's page (C7), $width wide, $brightness", (
        tester,
      ) async {
        await _pump(
          tester,
          const CupScreen(cupId: 'g1'),
          Size(width, 2400),
          brightness,
        );
        expect(find.text('Ready for the draw'), findsOneWidget);
        expect(find.text('First round · 4 matches · 4 byes'), findsOneWidget);
        expect(
          find.text(
            'Apam Park · Sat 29 Aug – Sun 30 Aug · first kick-off 9:00 am · every 90 min',
          ),
          findsOneWidget,
        );
        expect(find.text('Level at full time'), findsOneWidget);
        // Postpone (C10)
        await tester.tap(find.byTooltip('More'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Postpone'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          find.textContaining('The clubs in the Gala are told.'),
          findsOneWidget,
        );
        expect(find.text('Starts'), findsOneWidget);
        expect(
          find.textContaining('Pick the new date', findRichText: true),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
      testWidgets('Change the cup (C8), filled in, $width wide, $brightness', (
        tester,
      ) async {
        await _pump(
          tester,
          const CupFormScreen(cupId: 'c1'),
          Size(width, 3000),
          brightness,
        );
        expect(find.text('Change the cup'), findsOneWidget);
        expect(find.text('GEDFA Cup 2026/27'), findsWidgets);
        expect(find.text('18 teams'), findsOneWidget);
        expect(find.text('Quarter-finals'), findsOneWidget);
        expect(find.text('Save changes'), findsOneWidget);
      });
      testWidgets('Change the Gala (C8), filled in, $width wide, $brightness', (
        tester,
      ) async {
        await _pump(
          tester,
          const CupFormScreen(cupId: 'g1'),
          Size(width, 3000),
          brightness,
        );
        expect(find.text('Change the Gala'), findsOneWidget);
        expect(find.text('Apam Park'), findsOneWidget);
        // 12 of the 18 Division teams and 18 U17 sides
        expect(find.text('12 teams'), findsOneWidget);
        expect(find.text('24 teams left out'), findsOneWidget);
        expect(find.text('= 1 h 30 min'), findsOneWidget);
      });
    }
  }
  // SS-E: the picture the Standings tile gets with the table (Phase 5)
  for (final brightness in Brightness.values) {
    testWidgets('the ladder on a Home tile, $brightness', (tester) async {
      await _pump(
        tester,
        Center(
          child: Row(
            children: [
              for (final (icon, words) in [
                (AppIcons.standings, 'Standings'),
                (AppIcons.players, 'Division players'),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: GlanceTile(
                      icon: icon,
                      tone: AccentTone.violet,
                      value: 3,
                      valueText: icon == AppIcons.standings ? '3rd' : null,
                      label: words,
                      detail: 'Division · 14 points',
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Size(375, 260),
        brightness,
      );
      // The square and the faint one in the corner
      final ladders = tester
          .widgetList<ImageIcon>(find.byType(ImageIcon))
          .where(
            (i) =>
                (i.image! as AssetImage).assetName ==
                'assets/images/ladder.png',
          );
      expect(ladders.map((i) => i.size), containsAll([72.0]));
      expect(ladders, hasLength(2));
      expect(tester.takeException(), isNull);
      await _picture(tester, 'ladder-${brightness.name}');
    });
  }

  testWidgets('HT4: All results on Home opens the Results list', (
    tester,
  ) async {
    await _pump(
      tester,
      const TeamFixturesScreen(list: FixtureList.results, opened: '1'),
      const Size(360, 2400),
      Brightness.light,
    );
    expect(find.text('Result to come'), findsOneWidget);
    expect(find.byKey(const ValueKey('nextMatch')), findsNothing);
  });

  // Isaac, 27 Dec 2026: the card still said "after Phase 4"
  for (final (width, scale) in [(375.0, 1.0), (320.0, 1.3)]) {
    testWidgets('Results card: won, drawn and lost, $width wide', (
      tester,
    ) async {
      Fixture played(String id, int days, MatchResult? r, {bool home = true}) =>
          _match(
            id,
            round: days,
            from: Duration(days: -days),
            atHome: home,
            result: r,
          );
      MatchResult score(int h, int a, {String ending = 'fullTime'}) =>
          MatchResult(score: (home: h, away: a), ending: ending);
      Future<void> open(List<Fixture> mine) => _pump(
        tester,
        TeamFixturesScreen(list: FixtureList.results, opened: '${mine.length}'),
        Size(width, 1600),
        Brightness.light,
        textScale: scale,
        mine: mine,
      );
      Finder box(String number, String word) => find.ancestor(
        of: find.text(word),
        matching: find.byWidgetPredicate(
          (w) => w is GlassFact && w.number == number,
        ),
      );

      final done = [
        played('a', 6, score(2, 0)),
        // Won away: the score stays home team first
        played('b', 5, score(0, 1), home: false),
        played('c', 4, score(1, 1)),
        played('d', 3, score(3, 1), home: false),
      ];
      await open(done);
      expect(box('4', 'played'), findsOneWidget);
      expect(box('2', 'won'), findsOneWidget);
      expect(box('1', 'drawn'), findsOneWidget);
      expect(box('1', 'lost'), findsOneWidget);
      expect(find.text('to come'), findsNothing);
      expect(find.textContaining('Phase'), findsNothing);
      await _picture(tester, 'results-card-${width.round()}');

      // No report yet, and one the FA still has to decide
      await tester.pumpWidget(const SizedBox());
      await open([
        ...done,
        played('e', 2, null),
        played('f', 1, score(1, 0, ending: 'abandoned')),
      ]);
      expect(box('6', 'played'), findsOneWidget);
      expect(box('2', 'won'), findsOneWidget);
      expect(box('2', 'to come'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _picture(tester, 'results-card-to-come-${width.round()}');
    });
  }

  testWidgets("A cup's page with large text on a small phone", (tester) async {
    await _pump(
      tester,
      const CupScreen(cupId: 'g1'),
      const Size(320, 2400),
      Brightness.light,
      textScale: 1.3,
    );
    expect(find.text('Go to the draw'), findsOneWidget);
  });
  testWidgets('New cup (C2) with large text on a small phone', (tester) async {
    await _pump(
      tester,
      const CupFormScreen(),
      const Size(320, 3600),
      Brightness.light,
      textScale: 1.3,
    );
    expect(find.text('Save and go to the first draw'), findsOneWidget);
  });
  for (final width in [360.0, 1280.0]) {
    testWidgets('Make the season (G1), $width wide', (tester) async {
      await _pump(
        tester,
        const SeasonSetupScreen(),
        Size(width, 2400),
        Brightness.light,
      );
      expect(find.text('Make the draft'), findsOneWidget);
      expect(find.text('All 18 Division teams'), findsOneWidget);
    });

    testWidgets('Draft season (G2), 18 teams, $width wide', (tester) async {
      await _pump(
        tester,
        const SeasonDraftScreen(),
        Size(width, 2400),
        Brightness.dark,
      );
      expect(find.text('34'), findsOneWidget); // matchdays
      expect(find.text('306'), findsOneWidget); // matches
      expect(find.text('Publish and tell all teams'), findsOneWidget);
    });
  }

  for (final (id, what) in [
    ('m1', 'coming up'),
    ('m3', 'played'),
    ('m4', 'postponed'),
    ('j1', 'juvenile'),
  ]) {
    for (final width in [360.0, 1280.0]) {
      testWidgets('Match details, $what, $width wide', (tester) async {
        await _pump(
          tester,
          MatchDetailsScreen(fixtureId: id, isFa: true),
          Size(width, 2400),
          Brightness.light,
        );
        expect(find.text('Match info'), findsOneWidget);
        expect(find.text('Directions'), findsOneWidget);
      });
    }
  }

  testWidgets("the FA's Match details: View on a saved sheet (3.2)", (
    tester,
  ) async {
    await _pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'm1', isFa: true),
      const Size(360, 3000),
      Brightness.light,
    );
    expect(find.text('View'), findsOneWidget);
    // 3.3: the official sheet as a PDF, a draft before the lock
    expect(find.text('Official team sheet'), findsOneWidget);
    expect(find.textContaining('A draft until the lock'), findsOneWidget);
  });

  testWidgets("3.5a (MO1, MO2): the FA's officials, and the picker", (
    tester,
  ) async {
    await _pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'm1', isFa: true),
      const Size(360, 3000),
      Brightness.dark,
    );
    expect(find.text('Kwame Addo'), findsOneWidget);
    expect(find.text('2 of 5'), findsOneWidget);
    expect(find.text('Appoint'), findsNWidgets(3));
    await tester.tap(find.text('Appoint').first);
    await tester.pumpAndSettle();
    // Assistant 1: referees only, the referee of this match can't be picked
    expect(find.text('Esi Owusu'), findsOneWidget);
    expect(find.textContaining('Referee of this match'), findsOneWidget);
    expect(find.text('Kwesi Arthur'), findsOneWidget); // the commissioner row
    expect(tester.takeException(), isNull);
  });

  testWidgets("3.5a: a club sees the officials only from 24 hours before", (
    tester,
  ) async {
    await _pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'm1'),
      const Size(360, 3000),
      Brightness.light,
    );
    expect(find.textContaining('(24 hours before kick-off)'), findsOneWidget);
    expect(find.text('Kwame Addo'), findsNothing);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('3.5a (MO3): a matchday at once, $width wide', (tester) async {
      await _pump(
        tester,
        const AppointRoundScreen(
          competitionId: '2026-27_division-league',
          round: 4,
        ),
        Size(width, 1400),
        Brightness.light,
      );
      expect(find.text('Appoint officials'), findsOneWidget);
      expect(find.text('2 of 5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets("a team's Match details: View and Change on its saved sheet", (
    tester,
  ) async {
    await _pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'm1'),
      const Size(360, 3000),
      Brightness.light,
    );
    expect(find.text('View'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    // 3.3b: the team prints its own sheet
    expect(find.text('Print your team sheet'), findsOneWidget);
    expect(find.text('Open PDF'), findsOneWidget);
  });

  testWidgets('Match details with large text (130%) on a small phone', (
    tester,
  ) async {
    await _pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'm1'),
      const Size(320, 3000),
      Brightness.dark,
      textScale: 1.3,
    );
    expect(find.text('What changed'), findsOneWidget);
  });

  testWidgets('both tabs with large text (130%) on a small phone', (
    tester,
  ) async {
    await _pump(
      tester,
      const TeamFixturesScreen(),
      const Size(320, 3000),
      Brightness.light,
      textScale: 1.3,
    );
    await _pump(
      tester,
      const FaFixturesScreen(),
      const Size(320, 3000),
      Brightness.light,
      textScale: 1.3,
    );
  });
}
