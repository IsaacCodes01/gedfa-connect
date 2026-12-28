import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/match_details_screen.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/official_sheet_screen.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/presentation/referee_home_screen.dart';
import 'package:gedfa_connect/features/officials/presentation/referee_matches_screen.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/referee_kits.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/referee_matches_widgets.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/player_checks/data/player_check_repository.dart';
import 'package:gedfa_connect/features/player_checks/domain/player_check.dart';
import 'package:gedfa_connect/features/player_checks/presentation/check_players_screen.dart';
import 'package:gedfa_connect/features/players/data/player_photos.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_live_logs.dart';
import 'fake_match_reports.dart';

/// Records "The 4th official isn't here" instead of writing.
class _FakeOfficials implements OfficialsRepository {
  final absent = <bool>[];

  @override
  Future<void> setFourthAbsent(
    String fixtureId, {
    required bool absent,
    required String by,
  }) async => this.absent.add(absent);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records the commissioner's saves instead of writing (3.6b).
class _FakeChecks implements PlayerCheckRepository {
  final saved = <(String, CheckResult, String?)>[];

  @override
  Future<void> record({
    required Fixture fixture,
    required CheckLine line,
    required CheckResult result,
    String? note,
    required String by,
    required String byName,
  }) async => saved.add((line.playerId, result, note));

  @override
  Stream<MatchPlayerChecks> watch(String fixtureId) =>
      Stream.value(MatchPlayerChecks(fixtureId: fixtureId));
}

/// The referee's area (3.5b): Home (RD1), Matches (RD2), a match with
/// Can't make it (RD3); and the pieces behind them.
void main() {
  KitChoice kit(KitSlot slot, Color c) => KitChoice(
    slot: slot,
    kit: Kit(primary: c, shorts: Colors.white, socks: c),
    raw: const {},
  );

  final now = DateTime.now();
  Fixture match(String id, Duration from, String home, String away) => Fixture(
    id: id,
    season: '2026-27',
    competitionId: '2026-27_division-league',
    category: Competition.division,
    round: 4,
    home: FixtureSide(
      id: home.toLowerCase(),
      name: '$home Football Club of Gomoa',
      shortName: home,
      colour: Colors.red,
    ),
    away: FixtureSide(
      id: away.toLowerCase(),
      name: '$away Sporting Club',
      shortName: away,
      colour: Colors.green,
    ),
    kits: MatchKits(
      home: kit(KitSlot.home, const Color(0xFFB3122A)),
      away: kit(KitSlot.away, const Color(0xFF00703F)),
      homeGk: kit(KitSlot.goalkeeper, const Color(0xFF7B1FA2)),
      awayGk: kit(KitSlot.goalkeeper, const Color(0xFFFF9800)),
    ),
    kickoffAt: now.add(from),
    venue: 'Apam Park, Apam',
    status: FixtureStatus.scheduled,
  );

  final fixtures = [
    match('m1', const Duration(days: 2), 'RUF', 'AST'),
    match('m2', const Duration(days: 9), 'NYA', 'OJO'),
    match('m0', const Duration(days: -7), 'KWA', 'GST'),
    match('x', const Duration(days: 3), 'APC', 'AFY'),
    // In 30 minutes: the sheets are locked (3.5c)
    match('live', const Duration(minutes: 30), 'RUF', 'AST'),
  ];

  TeamSheet sheet(String teamId, String prefix) => TeamSheet(
    fixtureId: 'live',
    teamId: teamId,
    category: Competition.division,
    starters: [for (var i = 1; i <= 11; i++) '$prefix$i'],
    bench: ['${prefix}12'],
    captainId: '${prefix}4',
    goalkeeperId: '${prefix}1',
    numbers: {for (var i = 1; i <= 12; i++) '$prefix$i': i},
    players: {
      for (var i = 1; i <= 12; i++)
        '$prefix$i': SheetPlayer(
          id: '$prefix$i',
          name: '$teamId player $i',
          position: 'CB',
          usual: i,
          code:
              'GE26-${prefix == 'h' ? '00' : '01'}${i.toString().padLeft(2, '0')}',
        ),
    },
    savedAt: DateTime(2026, 11, 12, 10),
  );
  const me = AppointedOfficial(uid: 'r1', name: 'Kwame Addo');
  final mine = {
    'm1': const MatchOfficials(
      fixtureId: 'm1',
      places: {
        OfficialPlace.referee: me,
        OfficialPlace.assistant1: AppointedOfficial(
          uid: 'r2',
          name: 'Esi Owusu',
        ),
        OfficialPlace.commissioner: AppointedOfficial(
          uid: 'f1',
          name: 'Kwesi Arthur',
        ),
      },
    ),
    'm2': const MatchOfficials(
      fixtureId: 'm2',
      places: {OfficialPlace.assistant1: me},
    ),
    'm0': const MatchOfficials(
      fixtureId: 'm0',
      places: {OfficialPlace.fourth: me},
    ),
  };

  group('appointments', () {
    test('coming up in order, played newest first, only mine', () {
      final list = appointmentsOf('r1', mine, fixtures, now);
      expect([for (final a in list.upcoming) a.match.id], ['m1', 'm2']);
      expect(list.upcoming.first.place, OfficialPlace.referee);
      expect([for (final a in list.played) a.match.id], ['m0']);
    });

    test('the others in the match, short', () {
      expect(othersLine(mine['m1']!, 'r1'), 'E. Owusu (A1), K. Arthur (Com.)');
      expect(shortName('Kwame'), 'Kwame');
    });

    test("Can't make it goes when the person is taken off or replaced", () {
      final o = MatchOfficials(
        fixtureId: 'm1',
        places: mine['m1']!.places,
        cantMake: const {'r2': 'Family funeral'},
      );
      expect(o.withPlace(OfficialPlace.referee, null).cantMake, {
        'r2': 'Family funeral',
      });
      final replaced = o.withPlace(
        OfficialPlace.assistant1,
        const AppointedOfficial(uid: 'r3', name: 'Yaw Boadu'),
      );
      expect(replaced.cantMake, isEmpty);
      final back = MatchOfficials.fromMap(
        'm1',
        o.toMap(season: '2026-27', by: 'fa1'),
      );
      expect(back.cantMake, {'r2': 'Family funeral'});
    });
  });

  Future<void> pump(
    WidgetTester tester,
    Widget screen,
    Size size,
    Brightness b, {
    Map<String, MatchOfficials>? officials,
    _FakeChecks? checks,
    MatchPlayerChecks? found,
    LiveLog? log,
    _FakeOfficials? desk,
    List<Fixture>? season,
    DateTime? minute,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // 4a1: the match report's draft is kept on the device
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
          sharedPreferencesProvider.overrideWithValue(prefs),
          // 4a2: the live log so far (none), and a signal
          liveLogRepositoryProvider.overrideWithValue(FakeLiveLogs(log)),
          isOnlineProvider.overrideWith((ref) => Stream.value(true)),
          matchReportRepositoryProvider.overrideWithValue(FakeReports()),
          appUserProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(
                uid: 'r1',
                role: UserRole.referee,
                displayName: 'Kwame Addo',
              ),
            ),
          ),
          currentUserProvider.overrideWith((ref) => Stream.value(null)),
          leagueSettingsProvider.overrideWith(
            (ref) => Stream.value(const LeagueSettings()),
          ),
          seasonFixturesProvider.overrideWith(
            (ref) => Stream.value(season ?? fixtures),
          ),
          if (minute != null) minuteProvider.overrideWithValue(minute),
          myAppointmentsProvider.overrideWith(
            (ref) => Stream.value(officials ?? mine),
          ),
          fixtureProvider.overrideWith(
            (ref, id) => Stream.value(fixtures.firstWhere((f) => f.id == id)),
          ),
          fixtureHistoryProvider.overrideWith((ref, id) => Stream.value([])),
          matchOfficialsProvider.overrideWith(
            (ref, id) => Stream.value(
              (officials ?? mine)[id] ?? MatchOfficials(fixtureId: id),
            ),
          ),
          unreadCountProvider.overrideWithValue(1),
          teamSheetProvider.overrideWith(
            (ref, key) => Stream.value(
              key.$1 != 'live'
                  ? null
                  : key.$2 == 'ruf'
                  ? sheet('ruf', 'h')
                  : sheet('ast', 'a'),
            ),
          ),
          myNotificationsProvider.overrideWith((ref) => Stream.value([])),
          readMarkProvider.overrideWith(
            (ref) => Stream.value(const ReadMark()),
          ),
          pinnedAnnouncementProvider.overrideWithValue(null),
          myAudienceProvider.overrideWithValue('person:r1'),
          // 3.6b: the check so far (none) and no registered photos
          playerChecksProvider.overrideWith(
            (ref, id) =>
                Stream.value(found ?? MatchPlayerChecks(fixtureId: id)),
          ),
          if (desk != null) officialsRepositoryProvider.overrideWithValue(desk),
          playerPhotoProvider.overrideWith((ref, id) async => null),
          playerCheckRepositoryProvider.overrideWithValue(
            checks ?? _FakeChecks(),
          ),
        ],
        child: MaterialApp.router(
          theme: b == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
          routerConfig: GoRouter(
            initialLocation: '/s',
            routes: [GoRoute(path: '/s', builder: (_, _) => screen)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  for (final b in Brightness.values) {
    for (final width in [360.0, 1280.0]) {
      testWidgets('RD1 Home, $width wide, ${b.name}', (tester) async {
        await pump(tester, const RefereeHomeScreen(), Size(width, 1600), b);
        expect(find.text('You: Referee'), findsOneWidget);
        // HT2: the rest is in referee_home_test.dart
        expect(find.text('E. Owusu'), findsOneWidget);
        expect(find.text('Assistant 1'), findsNWidgets(2)); // and coming up
        expect(find.textContaining('2 appointments coming up'), findsOneWidget);
        expect(find.byType(SmallTeamKit), findsNWidgets(2));
        expect(find.byType(RefereeKit), findsNWidgets(2));
        expect(find.textContaining('You: black or'), findsOneWidget);
      });

      testWidgets('RD2 Matches (S11d), $width wide, ${b.name}', (tester) async {
        await pump(tester, const RefereeMatchesScreen(), Size(width, 1600), b);
        // The summary card: my next match (m1), my place, the counts
        expect(find.textContaining('Your next match'), findsOneWidget);
        expect(find.text('your place ›'), findsOneWidget);
        expect(find.text('done this season ›'), findsOneWidget);
        // The dropdowns, then the match after it (m2, Assistant 1)
        expect(find.byKey(const ValueKey('refListPill')), findsOneWidget);
        expect(find.text('Any match'), findsOneWidget);
        expect(find.text('You: Assistant 1'), findsOneWidget);
        expect(find.text('You: 4th official'), findsNothing);
        // "done this season ›" opens Played: dimmed, with its tag
        await tester.tap(find.byKey(const ValueKey('heroDone')));
        await tester.pumpAndSettle();
        expect(find.text('You: 4th official'), findsOneWidget);
        expect(find.text('Played'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }
  }

  group('S11d Matches dashboard', () {
    testWidgets('the filter: my place', (tester) async {
      await pump(
        tester,
        const RefereeMatchesScreen(),
        const Size(360, 1600),
        Brightness.light,
      );
      await tester.tap(find.byKey(const ValueKey('refListPill')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('refList-all')));
      await tester.pumpAndSettle();
      expect(find.text('You: 4th official'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('refFilterPill')));
      await tester.pumpAndSettle();
      // Only Division matches: no Competition part; only my places
      expect(find.text('COMPETITION'), findsNothing);
      expect(find.byKey(const ValueKey('refPlace-commissioner')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('refPlace-assistant')));
      await tester.pumpAndSettle();
      expect(find.text('Assistant'), findsOneWidget); // the pill's name
      expect(find.text('You: Assistant 1'), findsOneWidget);
      expect(find.text('You: Referee'), findsNothing);
      expect(find.text('You: 4th official'), findsNothing);
    });

    testWidgets('the search: a team or a ground', (tester) async {
      await pump(
        tester,
        const RefereeMatchesScreen(),
        const Size(360, 1600),
        Brightness.light,
      );
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'NYA');
      await tester.pumpAndSettle();
      // The summary card steps aside; only m2 is found
      expect(find.textContaining('Your next match'), findsNothing);
      expect(find.text('You: Assistant 1'), findsOneWidget);
      expect(find.text('You: Referee'), findsNothing);
    });

    testWidgets('the calendar marks my place', (tester) async {
      await pump(
        tester,
        const RefereeMatchesScreen(),
        const Size(360, 1600),
        Brightness.dark,
      );
      await tester.tap(find.byTooltip('Calendar'));
      await tester.pumpAndSettle();
      expect(find.byType(PlaceMark), findsWidgets);
      expect(find.byType(PlaceMarkLegend), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("the main referee's name when it isn't me", (tester) async {
      await pump(
        tester,
        const RefereeMatchesScreen(),
        const Size(360, 1600),
        Brightness.light,
        officials: {
          ...mine,
          'm2': const MatchOfficials(
            fixtureId: 'm2',
            places: {
              OfficialPlace.referee: AppointedOfficial(
                uid: 'r9',
                name: 'Yaw Darko',
              ),
              OfficialPlace.assistant1: me,
            },
          ),
        },
      );
      expect(find.text('Referee Yaw Darko', findRichText: true), findsOne);
      // Never my own name on my own match
      expect(find.text('Referee Kwame Addo', findRichText: true), findsNothing);
    });
  });

  testWidgets("RD3: a match for its official, Can't make it", (tester) async {
    await pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'm1', isOfficial: true),
      const Size(360, 2600),
      Brightness.light,
      desk: _FakeOfficials(),
    );
    expect(find.text('Kwame Addo (you)'), findsOneWidget);
    expect(find.text('Esi Owusu'), findsOneWidget);
    expect(find.textContaining('They open to you at'), findsOneWidget);
    // S11c: every colour that fits, as a kit with its name under it
    expect(find.text('Referee colour for this match:'), findsOneWidget);
    expect(find.byType(RefereeKit), findsWidgets);
    expect(find.text('black'), findsOneWidget);
    // 3.3: no official sheet before the lock
    expect(find.text('Official team sheet'), findsNothing);
    await tester.tap(find.text("Can't make it"));
    await tester.pumpAndSettle();
    expect(find.text("Can't make it?"), findsOneWidget);
  });

  testWidgets('3.5c (MC1): from the lock, both sheets with player IDs', (
    tester,
  ) async {
    await pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'live', isOfficial: true),
      const Size(360, 3200),
      Brightness.light,
      officials: {
        ...mine,
        'live': const MatchOfficials(
          fixtureId: 'live',
          places: {OfficialPlace.referee: me},
        ),
      },
    );
    // The home sheet open, with IDs; the away one a tap away
    expect(find.text('GE26-0004'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('GE26-0104'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // 3.3 (MC4): the official sheet as a PDF, from the lock
    expect(find.text('Official team sheet'), findsOneWidget);
    expect(find.text('Open PDF'), findsOneWidget);

    // The FA too, once a team has saved
    await pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'live', isFa: true),
      const Size(360, 3200),
      Brightness.light,
    );
    expect(find.text('Open PDF'), findsOneWidget);
  });

  testWidgets('4a1: only the main referee gets the report, from kick-off', (
    tester,
  ) async {
    Future<void> open(
      String id,
      OfficialPlace place, {
      LiveLog? log,
      bool isFa = false,
    }) async {
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        MatchDetailsScreen(fixtureId: id, isOfficial: !isFa, isFa: isFa),
        const Size(360, 3200),
        Brightness.light,
        officials: {
          // With a commissioner: without one the referee does it all (4d8)
          id: MatchOfficials(
            fixtureId: id,
            places: {
              OfficialPlace.commissioner: const AppointedOfficial(
                uid: 'f1',
                name: 'Kwesi Arthur',
              ),
              place: me,
            },
          ),
        },
        log: log,
      );
    }

    await open('m0', OfficialPlace.referee); // played
    expect(find.text('Write the report'), findsOneWidget);
    // Isaac, 25 Dec 2026: the words and the button ran into the card's edge
    final card = tester.getRect(
      find.ancestor(
        of: find.text('Your match report'),
        matching: find.byType(DashboardCard),
      ),
    );
    final button = tester.getRect(
      find.widgetWithText(FilledButton, 'Write the report'),
    );
    expect(button.left - card.left, greaterThanOrEqualTo(16));
    expect(card.right - button.right, greaterThanOrEqualTo(16));
    expect(card.bottom - button.bottom, greaterThanOrEqualTo(16));
    expect(
      tester.getRect(find.text('Your match report')).top - card.top,
      greaterThanOrEqualTo(16),
    );
    expect(
      find.text('Nobody kept a live log. Fill it in from your notes.'),
      findsOneWidget,
    );
    expect(find.text('Open the live log'), findsNothing);
    await open(
      'm0',
      OfficialPlace.referee,
      log: const LiveLog(
        stage: LiveStage.finished,
        byName: 'Nii Boateng',
        events: {
          1: MatchEvent(
            id: 1,
            type: MatchEventType.card,
            teamId: 'kwa',
            playerId: 'p1',
            minute: 9,
          ),
        },
      ),
    );
    expect(
      find.text(
        'Already filled from the live log. Check it against your notes; '
        '1 card needs a reason.',
      ),
      findsOneWidget,
    );
    expect(find.text('Check the report'), findsOneWidget);

    // 4a2: the 4th official, or the commissioner when there is none
    await open('m0', OfficialPlace.fourth);
    expect(find.text('Your match report'), findsNothing);
    expect(find.text('You are the 4th official'), findsOneWidget);
    expect(find.text('Open the live log'), findsOneWidget);
    await open('m0', OfficialPlace.commissioner, isFa: true);
    expect(find.text('You are the commissioner'), findsOneWidget);
    await open('m0', OfficialPlace.assistant1);
    expect(find.text('Open the live log'), findsNothing);
    await open('live', OfficialPlace.referee); // kicks off in 30 minutes
    expect(find.text('Your match report'), findsNothing);
    await open('live', OfficialPlace.fourth);
    expect(find.text('Open the live log'), findsNothing);
  });

  testWidgets("the 4th official isn't here: the commissioner takes the log", (
    tester,
  ) async {
    const nii = AppointedOfficial(uid: 'r2', name: 'Nii Boateng');
    MatchOfficials who({bool absent = false}) => MatchOfficials(
      fixtureId: 'x',
      places: const {OfficialPlace.fourth: nii, OfficialPlace.commissioner: me},
      fourthAbsent: absent ? const {'by': 'r1'} : null,
    );
    final desk = _FakeOfficials();
    Future<void> open(String id, {bool absent = false}) async {
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        MatchDetailsScreen(fixtureId: id, isOfficial: true),
        const Size(320, 3200),
        Brightness.light,
        officials: {id: who(absent: absent)},
        desk: desk,
      );
    }

    await open('m1'); // in 2 days: nothing yet
    expect(find.text('Not here?'), findsNothing);
    await open('live'); // locked, kicks off in 30 minutes
    expect(find.text('Nii Boateng, 4th official, keeps it'), findsOneWidget);
    await tester.tap(find.text('Not here?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(desk.absent, isEmpty);
    await tester.tap(find.text('Not here?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I keep the log'));
    await tester.pumpAndSettle();
    expect(desk.absent, [true]);

    await open('live', absent: true);
    expect(
      find.textContaining("Nii Boateng, 4th official, isn't here: you keep it"),
      findsOneWidget,
    );
    await open('m0', absent: true); // kicked off: the log is open
    expect(find.text('Open the live log'), findsOneWidget);
    await tester.tap(find.text('The 4th official has arrived'));
    await tester.pumpAndSettle();
    expect(desk.absent, [true, false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('4b2: my match report on Home, with the hours', (tester) async {
    // Played long enough ago to be late, after the reports came
    final late_ = match('late', Duration.zero, 'RUF', 'AST');
    final f = Fixture(
      id: 'late',
      season: late_.season,
      competitionId: late_.competitionId,
      category: late_.category,
      round: 4,
      home: late_.home,
      away: late_.away,
      kits: late_.kits,
      kickoffAt: DateTime(2027, 1, 9, 15),
      venue: late_.venue,
      status: FixtureStatus.scheduled,
    );
    for (final width in [320.0, 1280.0]) {
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        RefereeHomeScreen(now: DateTime(2027, 1, 10, 9)),
        Size(width, 1800),
        Brightness.dark,
        officials: {
          'late': const MatchOfficials(
            fixtureId: 'late',
            places: {OfficialPlace.referee: me},
          ),
        },
        season: [f],
        minute: DateTime(2027, 1, 10, 9),
      );
      expect(find.text('Match report to write'), findsOneWidget);
      // Above the next appointment (mockup SR3)
      expect(
        tester.getTopLeft(find.text('Needs you')).dy,
        lessThan(tester.getTopLeft(find.text('Next appointment')).dy),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('3.3: the PDF waits for the lock for an official', (
    tester,
  ) async {
    await pump(
      tester,
      const OfficialSheetScreen(fixtureId: 'm1', viewer: SheetViewer.official),
      const Size(360, 800),
      Brightness.light,
    );
    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text('Print'), findsNothing);
  });

  testWidgets("RD3 after telling the FA, and the FA's view of it", (
    tester,
  ) async {
    final told = {
      'm1': MatchOfficials(
        fixtureId: 'm1',
        places: mine['m1']!.places,
        cantMake: const {'r1': 'Family funeral'},
      ),
    };
    await pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'm1', isOfficial: true),
      const Size(360, 2600),
      Brightness.dark,
      officials: told,
    );
    expect(
      find.textContaining("You told the FA you can't make it"),
      findsOneWidget,
    );
    expect(find.text("Can't make it"), findsNothing);
    // HT2: it can be taken back until kick-off
    expect(find.text('I can come after all'), findsOneWidget);
    await pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'm1', isFa: true),
      const Size(360, 2600),
      Brightness.light,
      officials: told,
    );
    expect(find.text('Can\'t make it: "Family funeral"'), findsOneWidget);
  });

  group('3.6b players check (MC2)', () {
    final asCommissioner = {
      ...mine,
      'live': const MatchOfficials(
        fixtureId: 'live',
        places: {OfficialPlace.commissioner: me},
      ),
    };

    testWidgets('Match details: the commissioner gets Check players', (
      tester,
    ) async {
      await pump(
        tester,
        const MatchDetailsScreen(fixtureId: 'live', isOfficial: true),
        const Size(360, 3600),
        Brightness.light,
        officials: asCommissioner,
      );
      expect(find.text('You are the commissioner'), findsOneWidget);
      expect(find.text('Check players'), findsOneWidget);
    });

    testWidgets('the referee gets Check players only with no commissioner', (
      tester,
    ) async {
      const other = AppointedOfficial(uid: 'f1', name: 'Kwesi Arthur');
      for (final alone in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        await pump(
          tester,
          const MatchDetailsScreen(fixtureId: 'live', isOfficial: true),
          const Size(360, 3600),
          Brightness.light,
          officials: {
            ...mine,
            'live': MatchOfficials(
              fixtureId: 'live',
              places: {
                OfficialPlace.referee: me,
                if (!alone) OfficialPlace.commissioner: other,
              },
            ),
          },
        );
        expect(
          find.text('Check players'),
          alone ? findsOneWidget : findsNothing,
        );
      }
    });

    for (final b in Brightness.values) {
      for (final width in [360.0, 1280.0]) {
        testWidgets('Check players, $width wide, ${b.name}', (tester) async {
          final checks = _FakeChecks();
          await pump(
            tester,
            const CheckPlayersScreen(fixtureId: 'live'),
            Size(width, 900),
            b,
            officials: asCommissioner,
            checks: checks,
          );
          expect(find.textContaining('0 of 12 checked'), findsOneWidget);
          expect(find.text('ruf player 1'), findsOneWidget);
          expect(find.text('No registered photo found'), findsOneWidget);

          await tester.tap(find.text('Matches'));
          await tester.pumpAndSettle();
          expect(checks.saved.single.$1, 'h1');
          expect(checks.saved.single.$2, CheckResult.match);
          // On to the next player
          expect(find.text('ruf player 2'), findsOneWidget);

          await tester.tap(find.text("Doesn't match"));
          await tester.pumpAndSettle();
          expect(find.text("ruf player 2 doesn't match"), findsOneWidget);
          await tester.enterText(find.byType(TextField), 'Looks older');
          await tester.pumpAndSettle();
          await tester.tap(find.text('Record'));
          await tester.pumpAndSettle();
          expect(checks.saved.last, (
            'h2',
            CheckResult.mismatch,
            'Looks older',
          ));
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('another official may look; only the commissioner records', (
      tester,
    ) async {
      final checks = _FakeChecks();
      await pump(
        tester,
        const CheckPlayersScreen(fixtureId: 'live'),
        const Size(360, 900),
        Brightness.light,
        officials: {
          ...mine,
          'live': const MatchOfficials(
            fixtureId: 'live',
            places: {
              OfficialPlace.referee: me,
              OfficialPlace.commissioner: AppointedOfficial(
                uid: 'f1',
                name: 'Kwesi Arthur',
              ),
            },
          ),
        },
        checks: checks,
      );
      expect(find.textContaining('Only the commissioner'), findsOneWidget);
      await tester.tap(find.text('Matches'));
      await tester.pumpAndSettle();
      expect(checks.saved, isEmpty);
    });

    testWidgets('before the lock: not yet', (tester) async {
      await pump(
        tester,
        const CheckPlayersScreen(fixtureId: 'm1'),
        const Size(360, 800),
        Brightness.light,
      );
      expect(find.text('Not yet'), findsOneWidget);
    });
  });

  testWidgets("3.6c (MC5): the FA's Match details shows what the check found", (
    tester,
  ) async {
    await pump(
      tester,
      const MatchDetailsScreen(fixtureId: 'live', isFa: true),
      const Size(360, 3600),
      Brightness.light,
      officials: {
        ...mine,
        'live': const MatchOfficials(
          fixtureId: 'live',
          places: {
            OfficialPlace.commissioner: AppointedOfficial(
              uid: 'f1',
              name: 'Kwesi Arthur',
            ),
          },
        ),
      },
      found: MatchPlayerChecks(
        fixtureId: 'live',
        byName: 'Kwesi Arthur',
        results: {
          for (var i = 1; i <= 12; i++)
            'a$i': const PlayerCheck(result: CheckResult.match, teamId: 'ast'),
          'h1': const PlayerCheck(result: CheckResult.match, teamId: 'ruf'),
          'h2': PlayerCheck(
            result: CheckResult.mismatch,
            teamId: 'ruf',
            note: 'Looks older',
            at: DateTime(2026, 11, 14, 13, 52),
          ),
        },
      ),
    );
    expect(find.text('Players check'), findsOneWidget);
    expect(find.textContaining("1 didn't match"), findsOneWidget);
    expect(
      find.textContaining('#2 ruf player 2 · "Looks older"'),
      findsOneWidget,
    );
    expect(find.textContaining('12 of 12 matched'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
