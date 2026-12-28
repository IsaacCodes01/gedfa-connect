// HT4: the team's Home in every state (mockup ht-home-screens.html, Team
// admin): another day, match day, one side or four, phone and laptop.
// To look at the screens: TEAM_HOME_OUT=folder flutter test this file
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/dashboard/presentation/team_dashboard_screen.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/match_card_parts.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/notifications/domain/announcement.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/match_day_board.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/players/data/player_profile_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/suspensions/data/player_suspension_repository.dart';
import 'package:gedfa_connect/features/suspensions/domain/player_suspension.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';
import 'package:gedfa_connect/features/teams/data/correction_request_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

Team _club({
  Set<Competition> categories = const {
    Competition.division,
    Competition.juvenile,
  },
  List<AgeGroup>? groups,
}) => Team(
  id: 'ruf',
  name: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Apam',
  categories: categories,
  juvenileCategories: groups ?? const [AgeGroup.u15, AgeGroup.u17],
  adminUids: const ['u'],
  requestUid: 'req',
);

KitChoice _kit(KitSlot slot, Color c, [Color shorts = Colors.white]) =>
    KitChoice(
      slot: slot,
      kit: Kit(primary: c, shorts: shorts, socks: c),
      raw: const {},
    );

const _red = Color(0xFFB3122A);
const _blue = Color(0xFF1E88E5);

Fixture _match(
  String id,
  DateTime at, {
  bool home = false,
  String them = 'Ojobi Rangers',
  String short = 'OJO',
  AgeGroup? group,
  String venue = 'Ojobi Park',
  int round = 8,
  MatchResult? result,
  String? cup,
}) {
  final b = group == null ? '' : ' B';
  final us = FixtureSide(
    id: 'ruf',
    name: 'Royal Unique FC$b',
    shortName: 'RUF$b',
    colour: _blue,
  );
  final other = FixtureSide(
    id: short.toLowerCase(),
    name: them,
    shortName: short,
    colour: _red,
  );
  final ours = _kit(
    home ? KitSlot.home : KitSlot.away,
    home ? _blue : Colors.white,
    home ? Colors.white : _blue,
  );
  final theirs = _kit(home ? KitSlot.away : KitSlot.home, _red);
  final ourGk = _kit(KitSlot.goalkeeper, const Color(0xFFFF9800));
  final theirGk = _kit(KitSlot.goalkeeper, const Color(0xFF7B1FA2));
  final category = group == null ? Competition.division : Competition.juvenile;
  return Fixture(
    id: id,
    season: '2026-27',
    competitionId: cup ?? '2026-27_${category.name}-league',
    category: category,
    ageGroup: group,
    round: round,
    home: home ? us : other,
    away: home ? other : us,
    kits: MatchKits(
      home: home ? ours : theirs,
      away: home ? theirs : ours,
      homeGk: home ? ourGk : theirGk,
      awayGk: home ? theirGk : ourGk,
    ),
    kickoffAt: at,
    venue: venue,
    status: FixtureStatus.scheduled,
    result: result,
  );
}

MatchResult _score(int home, int away) =>
    MatchResult(score: (home: home, away: away), isApproved: true);

// Sat 2 Jan 2027, 3 pm: the Division; Wed 6 Jan: the U15
final _kickoff = DateTime(2027, 1, 2, 15);
final _m8 = _match('m8', _kickoff);
final _u1 = _match(
  'u1',
  DateTime(2027, 1, 6, 15, 30),
  home: true,
  them: 'Asebu Stars B',
  short: 'AST B',
  group: AgeGroup.u15,
  venue: 'Royal Park',
  round: 2,
);
final _old = [
  _match('r1', DateTime(2026, 12, 19, 15), result: _score(1, 2)),
  _match('r2', DateTime(2026, 12, 12, 15), result: _score(1, 1)),
  _match('r3', DateTime(2026, 12, 5, 15), result: _score(3, 0)),
  _match(
    'r4',
    DateTime(2026, 12, 16, 15),
    group: AgeGroup.u15,
    result: _score(0, 1),
  ),
];
final _season = [_u1, _m8, ..._old];

Player _player(
  String id,
  String name,
  int n, {
  AgeGroup? group,
  ApprovalStatus status = ApprovalStatus.approved,
  String? reason,
}) => Player(
  id: id,
  teamId: 'ruf',
  teamName: 'Royal Unique FC',
  category: group == null ? Competition.division : Competition.juvenile,
  ageGroup: group,
  fullName: name,
  dob: DateTime(2000),
  position: n == 1 ? Position.gk : Position.values.last,
  jerseyNo: n,
  status: status,
  rejectionReason: reason,
);

final _players = [
  _player('kofi', 'Kofi Owusu', 6),
  _player('emma', 'Emmanuel Appiah', 14),
  for (var i = 1; i <= 19; i++) _player('d$i', 'Player $i', i),
  for (var i = 1; i <= 16; i++)
    _player('j$i', 'Junior $i', i, group: AgeGroup.u15),
  for (var i = 1; i <= 18; i++)
    _player('s$i', 'Senior $i', i, group: AgeGroup.u17),
  _player(
    'isaac',
    'Isaac Baah',
    19,
    group: AgeGroup.u17,
    status: ApprovalStatus.rejected,
    reason: 'the photo is not clear',
  ),
  _player('new1', 'New One', 40, status: ApprovalStatus.pending),
  _player('new2', 'New Two', 41, status: ApprovalStatus.pending),
];

BanStatus _ban(String id) => BanStatus(
  suspension: PlayerSuspension(
    id: 'b',
    playerId: id,
    playerName: 'Kofi Owusu',
    teamId: 'ruf',
    teamName: 'Royal Unique FC',
    season: '2026-27',
    competition: const BanCompetition.division(),
    reason: BanReason.redCard,
    matches: 1,
    fixtureIds: const ['m8'],
  ),
  left: 1,
  toMiss: [_m8],
  notInCalendar: 0,
);

/// d1 in goal with 1, then odd numbers up to 99, so the order is checked.
TeamSheet _sheet(String fixture, {String team = 'ruf'}) => TeamSheet(
  fixtureId: fixture,
  teamId: team,
  category: Competition.division,
  starters: ['d11', for (var i = 1; i <= 10; i++) 'd$i'],
  bench: [for (var i = 12; i <= 18; i++) 'd$i'],
  goalkeeperId: 'd1',
  savedAt: DateTime(2026, 12, 18),
  numbers: {for (var i = 1; i <= 18; i++) 'd$i': i == 11 ? 99 : i},
);

const _pinned = Announcement(
  id: 'a',
  title: 'Managers meeting on Friday',
  body: 'All team managers meet at the District Assembly hall at 10:00 am.',
  to: Audience.everyone,
  important: true,
  pinned: true,
  createdBy: 'fa',
  createdByName: 'GEDFA',
);

const _phone = Size(390, 1800);
const _laptop = Size(1366, 1250);

Future<GoRouter> _pump(
  WidgetTester tester,
  DateTime now, {
  Size size = _phone,
  Brightness look = Brightness.light,
  double textScale = 1,
  Team? team,
  List<Fixture>? season,
  Stream<List<Fixture>>? fixtures,
  Map<String, TeamSheet> sheets = const {},
  TeamSheet? theirs,
  List<Player>? players,
  int fee = 500,
  bool waiting = true,
  Announcement? pinned = _pinned,
  HomeGround? ground = const HomeGround(pitch: PitchType.grass),
  String? picture,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  Widget page(BuildContext _, GoRouterState state) => Text('page ${state.uri}');
  final router = GoRouter(
    initialLocation: '/team/home',
    routes: [
      GoRoute(
        path: '/team/home',
        builder: (_, _) => TeamDashboardScreen(now: now),
      ),
      for (final path in const [
        '/:a',
        '/:a/:b',
        '/:a/:b/:c',
        '/:a/:b/:c/:d',
        '/:a/:b/:c/:d/:e',
        '/:a/:b/:c/:d/:e/:f',
      ])
        GoRoute(path: path, builder: page),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
        sharedPreferencesProvider.overrideWithValue(prefs),
        myTeamProvider.overrideWith((ref) => Stream.value(team ?? _club())),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            const AppUser(uid: 'u', role: null, displayName: 'Isaac Otabil'),
          ),
        ),
        isOnlineProvider.overrideWith((ref) => Stream.value(true)),
        currentUserProvider.overrideWith((ref) => Stream.value(null)),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(const LeagueSettings()),
        ),
        myTeamSheetsProvider.overrideWith((ref) => Stream.value(sheets)),
        teamSheetProvider.overrideWith((ref, key) => Stream.value(theirs)),
        matchOfficialsProvider.overrideWith(
          (ref, id) => Stream.value(
            MatchOfficials(
              fixtureId: id,
              places: const {
                OfficialPlace.referee: AppointedOfficial(
                  uid: 'r',
                  name: 'Kwame Addo',
                ),
              },
            ),
          ),
        ),
        myFixturesProvider.overrideWith(
          (ref) => fixtures ?? Stream.value(season ?? _season),
        ),
        teamPlayersProvider.overrideWith(
          (ref) => Stream.value(players ?? _players),
        ),
        myBansProvider.overrideWithValue({'kofi': _ban('kofi')}),
        teamProfilesProvider.overrideWith(
          (ref) => Stream.value(const {
            'emma': PlayerProfile(
              playerId: 'emma',
              teamId: 'ruf',
              availability: Availability.injured,
            ),
          }),
        ),
        myCorrectionRequestProvider.overrideWith((ref) => Stream.value(null)),
        myHomeGroundProvider.overrideWith((ref) => Stream.value(ground)),
        feeSummaryProvider.overrideWith(
          (ref, uid) => Stream.value(FeeSummary(confirmed: 300, fee: fee)),
        ),
        clubPaymentsProvider.overrideWith(
          (ref, uid) => Stream.value([
            if (waiting)
              const Payment(
                id: 'pay',
                requestUid: 'req',
                teamName: 'Royal Unique FC',
                season: '2026-27',
                method: PaymentMethod.momo,
                status: PaymentStatus.waiting,
                amount: 200,
              ),
          ]),
        ),
        myTeamChangesProvider.overrideWith((ref) => Stream.value([])),
        pinnedAnnouncementProvider.overrideWithValue(pinned),
        myNotificationsProvider.overrideWith((ref) => Stream.value([])),
        seasonCupsProvider.overrideWith((ref) => Stream.value([])),
        upcomingScreeningsProvider.overrideWith((ref) => Stream.value([])),
        unreadCountProvider.overrideWithValue(3),
        myAudienceProvider.overrideWithValue('team'),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        // The app's own theme: its full-width buttons once broke a row
        theme: look == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(key: const ValueKey('picture'), child: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  _noError(tester);

  final out = Platform.environment['TEAM_HOME_OUT'];
  if (out != null && picture != null) {
    final box = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('picture')),
    );
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 1.5);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$picture.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }
  return router;
}

/// No overflow, with the whole message (which widget) when there is one.
void _noError(WidgetTester tester) {
  final error = tester.takeException();
  expect(
    error,
    isNull,
    reason: error is FlutterError ? error.toStringDeep() : '$error',
  );
}

/// Taps [what] and says which page opened.
Future<String> _opens(WidgetTester tester, GoRouter router, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
  _noError(tester);
  final at = router.state.uri.toString();
  return at;
}

double _y(WidgetTester t, String s) => t.getTopLeft(find.text(s).first).dy;

void main() {
  // Tue 29 Dec 2026, 9 am
  final tuesday = DateTime(2026, 12, 29, 9);
  final noon = DateTime(2027, 1, 2, 12);

  group('another day', () {
    for (final b in Brightness.values) {
      testWidgets('phone, ${b.name}: the order of the mockup', (tester) async {
        await _pump(tester, tuesday, look: b, picture: 'normal-${b.name}');
        expect(find.textContaining('Good morning'), findsOneWidget);
        expect(find.text('Player registration open'), findsOneWidget);
        final order = [
          'Next matches',
          'Needs you',
          'Recent results',
          'Squad',
          'With GEDFA',
        ].map((s) => _y(tester, s)).toList();
        expect(order, [...order]..sort());
        // Gone since HT4, and nothing about a table before Phase 5
        for (final old in [
          'Match calendar',
          'Coming up',
          'Coming later',
          'Your position',
          'Table',
        ]) {
          expect(find.text(old), findsNothing, reason: old);
        }
      });
    }

    testWidgets('4d2: the home ground reminder, and "Not now" for 7 days', (
      tester,
    ) async {
      final title = find.text(
        'Add your home ground details for match-day checks',
      );
      await _pump(tester, tuesday);
      expect(title, findsNothing); // the club has said something
      final router = await _pump(
        tester,
        tuesday,
        ground: null,
        picture: 'ground',
      );
      expect(title, findsOneWidget);
      expect(_y(tester, 'Needs you'), greaterThan(tester.getTopLeft(title).dy));
      expect(
        await _opens(tester, router, find.text('Add them')),
        // (this router has no full-screen pages, so `open` adds back=)
        startsWith(Routes.teamHomeGround),
      );
      await _pump(tester, tuesday, ground: null, size: const Size(320, 1900));
      await tester.ensureVisible(find.text('Not now'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(title, findsNothing);
    });

    testWidgets('320 wide, and text at 130%', (tester) async {
      await _pump(
        tester,
        tuesday,
        size: const Size(320, 1900),
        picture: 'normal-320',
      );
      await _pump(tester, tuesday, size: const Size(360, 2400), textScale: 1.3);
    });

    testWidgets('a pill for each side; a tap slides to it', (tester) async {
      await _pump(tester, tuesday);
      expect(find.text('Division · Sat 2 Jan'), findsOneWidget);
      expect(find.text('U15 · Wed 6 Jan'), findsOneWidget);
      // Both sheets are still to do
      expect(find.byKey(const ValueKey('pillDot-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('pillDot-1')), findsOneWidget);
      final card = find.text('Asebu Stars B').first;
      expect(tester.getCenter(card).dx, greaterThan(390));
      await tester.tap(find.text('U15 · Wed 6 Jan'));
      await tester.pumpAndSettle();
      expect(tester.getCenter(card).dx, lessThan(390));
      expect(
        tester.getSize(find.byKey(const ValueKey('sideDot1'))).width,
        greaterThan(
          tester.getSize(find.byKey(const ValueKey('sideDot0'))).width,
        ),
      );
    });

    testWidgets('Needs you: who was sent back and why; a tap fixes it', (
      tester,
    ) async {
      final router = await _pump(tester, tuesday);
      expect(find.text('3 to do'), findsOneWidget);
      expect(find.text('U17 · the photo is not clear'), findsOneWidget);
      expect(find.text('Season fee: GH₵ 200 left'), findsOneWidget);
      expect(find.text('U15: add 2 more players'), findsOneWidget);
      expect(
        await _opens(tester, router, find.text('Isaac Baah was sent back')),
        contains('isaac'),
      );
    });

    testWidgets('Squad tiles count, and open the Squad on those players', (
      tester,
    ) async {
      final router = await _pump(tester, tuesday);
      // 21 approved, one suspended, one injured
      expect(find.text('Can play on Saturday'), findsOneWidget);
      expect(find.textContaining('19', findRichText: true), findsWidgets);
      expect(
        find.text('K. Owusu suspended, E. Appiah injured'),
        findsOneWidget,
      );
      expect(find.text('U15 16'), findsOneWidget);
      final at = await _opens(tester, router, find.text('Not available'));
      expect(at, startsWith('/team?'));
      expect(at, contains('side=Division'));
      expect(at, contains('show=out'));
    });

    testWidgets('Recent results: the pill is kept; All results opens there', (
      tester,
    ) async {
      final router = await _pump(tester, tuesday);
      expect(find.text('W'), findsOneWidget);
      expect(find.text('D'), findsOneWidget);
      expect(find.text('L'), findsOneWidget);
      // The home team first: we won 2–1 away, so it is 1–2
      expect(find.text('1–2'), findsOneWidget);
      expect(find.text('2–1'), findsNothing);
      await tester.ensureVisible(find.text('All'));
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('W'), findsNWidgets(2));
      expect(find.text('Div'), findsNWidgets(3));
      expect(
        await _opens(tester, router, find.text('All results ›')),
        contains('list=results'),
      );
    });

    testWidgets('With GEDFA: what waits opens in place', (tester) async {
      await _pump(tester, tuesday);
      expect(find.text('2 things wait for the FA'), findsOneWidget);
      expect(find.text('2 new players · payment of GH₵ 200'), findsOneWidget);
      expect(find.text('Payment of GH₵ 200'), findsNothing);
      await tester.ensureVisible(find.text('2 things wait for the FA'));
      await tester.tap(find.text('2 things wait for the FA'));
      await tester.pumpAndSettle();
      _noError(tester);
      expect(find.text('Payment of GH₵ 200'), findsOneWidget);
    });

    testWidgets('nothing waits, nothing pinned: no With GEDFA', (tester) async {
      await _pump(
        tester,
        tuesday,
        waiting: false,
        pinned: null,
        players: [for (var i = 1; i <= 18; i++) _player('d$i', 'P $i', i)],
        team: _club(categories: {Competition.division}),
        season: [_m8],
        fee: 300,
      );
      expect(find.text('With GEDFA'), findsNothing);
      expect(find.text('Everyone approved can play'), findsOneWidget);
    });

    testWidgets('a Division club: one card, no pills, no Juvenile tile', (
      tester,
    ) async {
      await _pump(
        tester,
        tuesday,
        team: _club(categories: {Competition.division}),
        season: [_m8, ..._old.take(3)],
        picture: 'division-only',
      );
      expect(find.text('Next match'), findsOneWidget);
      expect(find.text('Division · Sat 2 Jan'), findsNothing);
      expect(find.text('Juvenile players'), findsNothing);
      expect(find.text('All'), findsNothing);
    });

    testWidgets('four sides, phone and laptop', (tester) async {
      final four = [
        ..._season,
        _match('u3', DateTime(2027, 1, 7, 15), group: AgeGroup.u13),
        _match('u7', DateTime(2027, 1, 9, 10), group: AgeGroup.u17),
      ];
      final club = _club(groups: AgeGroup.values);
      await _pump(tester, tuesday, team: club, season: four, picture: 'four');
      expect(find.byKey(const ValueKey('sideDot3')), findsOneWidget);
      await _pump(
        tester,
        tuesday,
        team: club,
        season: four,
        size: _laptop,
        picture: 'laptop-four',
      );
      // All of them at once: no pills over the matches
      expect(find.byKey(const ValueKey('sideDot0')), findsNothing);
      expect(find.text('Make it'), findsNWidgets(4));
    });

    testWidgets('laptop: matches and Squad left, the rest right', (
      tester,
    ) async {
      for (final b in Brightness.values) {
        await _pump(
          tester,
          tuesday,
          size: _laptop,
          look: b,
          picture: 'laptop-${b.name}',
        );
      }
      final right = tester.getTopLeft(find.text('Needs you')).dx;
      expect(tester.getTopLeft(find.text('Squad')).dx, lessThan(right));
      expect(tester.getTopLeft(find.text('Recent results')).dx, right);
      expect(tester.getTopLeft(find.text('With GEDFA')).dx, right);
      await _pump(tester, tuesday, size: const Size(800, 1800));
    });

    testWidgets("matches that can't be read: said so, with Try again", (
      tester,
    ) async {
      await _pump(tester, tuesday, fixtures: Stream.error('no internet'));
      expect(find.text('Try again'), findsOneWidget);
      expect(find.textContaining('No match'), findsNothing);
    });
  });

  group('match day', () {
    final saved = {'m8': _sheet('m8')};

    for (final b in Brightness.values) {
      testWidgets('nothing saved, ${b.name}: the red card first', (
        tester,
      ) async {
        final router = await _pump(
          tester,
          noon,
          look: b,
          picture: 'day-not-started-${b.name}',
          sheets: {'r1': _sheet('r1')},
        );
        expect(find.text('MATCH DAY · DIVISION · MATCHDAY 8'), findsOneWidget);
        expect(
          find.text('Royal Unique FC · away at Ojobi Park'),
          findsOneWidget,
        );
        expect(find.byType(MatchDayBoard), findsOneWidget);
        expect(
          find.text(
            'It locks at 2:00 pm. After that nobody can make or change it.',
          ),
          findsOneWidget,
        );
        final order = [
          'Team sheet: not started',
          "Can't play today",
          'Today',
          'Next · Wed 6 January',
          '3 other things can wait',
        ].map((s) => _y(tester, s)).toList();
        expect(order, [...order]..sort());
        expect(find.text('6 Kofi Owusu'), findsOneWidget);
        expect(find.text('Marked injured in Profiles'), findsOneWidget);
        expect(find.text('Referee: Kwame Addo'), findsOneWidget);
        expect(find.text('RUF B v Asebu Stars B'), findsOneWidget);
        // Only GEDFA's Remind button (HT6) brings this line
        expect(find.textContaining('reminded you'), findsNothing);
        expect(
          await _opens(tester, router, find.text('Start from last sheet')),
          contains('view=last'),
        );
      });

      testWidgets('saved, ${b.name}: the eleven with their numbers', (
        tester,
      ) async {
        await _pump(
          tester,
          DateTime(2027, 1, 2, 13, 10),
          look: b,
          sheets: saved,
          picture: 'day-saved-${b.name}',
        );
        expect(find.text('0:50'), findsOneWidget);
        expect(find.text('Team sheet saved · 18 players'), findsOneWidget);
        final shirts = tester
            .widgetList<NumberedShirt>(find.byType(NumberedShirt))
            .toList();
        // The goalkeeper first, then by number (this match's numbers)
        expect(shirts.map((s) => s.number), [
          1,
          2,
          3,
          4,
          5,
          6,
          7,
          8,
          9,
          10,
          99,
        ]);
        expect(shirts.first.kit.primary, const Color(0xFFFF9800));
        expect(shirts[1].kit.primary, Colors.white);
      });
    }

    testWidgets('the numbers stay inside the shirts, on a small phone too', (
      tester,
    ) async {
      for (final width in [320.0, 390.0, 1366.0]) {
        await _pump(
          tester,
          DateTime(2027, 1, 2, 13, 10),
          size: Size(width, 1900),
          sheets: saved,
          picture: 'day-saved-${width.toInt()}',
        );
        final shirts = find.byType(NumberedShirt);
        expect(shirts, findsNWidgets(11));
        for (var i = 0; i < 11; i++) {
          final shirt = tester.getRect(shirts.at(i));
          final number = tester.getRect(
            find.descendant(of: shirts.at(i), matching: find.byType(Text)),
          );
          expect(shirt.width, lessThanOrEqualTo(30));
          expect(shirt.contains(number.topLeft), isTrue);
          expect(shirt.contains(number.bottomRight), isTrue);
          expect(number.width, lessThan(shirt.width * 0.62));
          expect(shirt.left, greaterThanOrEqualTo(0));
          expect(shirt.right, lessThanOrEqualTo(width));
        }
      }
    });

    testWidgets('locked: their sheet opens, or it says there is none', (
      tester,
    ) async {
      final locked = DateTime(2027, 1, 2, 14, 15);
      final router = await _pump(
        tester,
        locked,
        sheets: saved,
        theirs: _sheet('m8', team: 'ojo'),
        picture: 'day-locked',
      );
      expect(find.text('Both sheets are locked'), findsOneWidget);
      expect(find.text("Now you can see Ojobi Rangers' 18"), findsOneWidget);
      expect(
        await _opens(tester, router, find.text("See Ojobi Rangers' sheet")),
        contains('m8'),
      );
      await _pump(tester, locked, sheets: saved);
      expect(find.text('Ojobi Rangers saved no team sheet'), findsOneWidget);
      expect(find.text('Both sheets are locked'), findsNothing);
      await _pump(tester, locked, picture: 'day-missed');
      expect(find.text('No team sheets'), findsOneWidget);
      expect(find.text('Make team sheet'), findsNothing);
    });

    testWidgets('playing, waiting for the report, the score', (tester) async {
      await _pump(
        tester,
        DateTime(2027, 1, 2, 15, 40),
        sheets: saved,
        picture: 'day-playing',
      );
      expect(find.text('The match is on'), findsOneWidget);
      expect(find.text("Can't play today"), findsNothing);
      expect(find.text('Today'), findsNothing);

      final evening = DateTime(2027, 1, 2, 18);
      await _pump(tester, evening, sheets: saved);
      expect(find.text("Waiting for the referee's report"), findsOneWidget);

      final router = await _pump(
        tester,
        evening,
        sheets: saved,
        season: [
          _match(
            'm8',
            _kickoff,
            result: const MatchResult(score: (home: 1, away: 2)),
          ),
          _u1,
        ],
        picture: 'day-score',
      );
      expect(find.text('1–2'), findsOneWidget);
      expect(find.text('The score is in'), findsOneWidget);
      expect(
        find.text('Scorers and cards open when the FA approves the report'),
        findsOneWidget,
      );
      expect(
        await _opens(tester, router, find.text('See the match')),
        contains('m8'),
      );
    });

    testWidgets('two sides today: a pill each, with the time', (tester) async {
      await _pump(
        tester,
        DateTime(2027, 1, 2, 8),
        season: [
          _m8,
          _match('u9', DateTime(2027, 1, 2, 10), group: AgeGroup.u15),
        ],
        sheets: saved,
        picture: 'day-two',
      );
      expect(find.text('U15 · 10:00 am'), findsOneWidget);
      expect(find.text('Division · 3:00 pm'), findsOneWidget);
      // Only the U15 sheet is still to make
      expect(find.byKey(const ValueKey('pillDot-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('pillDot-1')), findsNothing);
      // The U15 has nobody out; the pages are as different as the sides
      expect(find.text("Can't play today"), findsOneWidget);
    });

    testWidgets('laptop and 320', (tester) async {
      await _pump(tester, noon, size: _laptop, picture: 'laptop-day');
      expect(
        tester.getTopLeft(find.text('Today')).dx,
        greaterThan(tester.getTopLeft(find.text("Can't play today")).dx),
      );
      await _pump(tester, noon, size: const Size(320, 1900));
    });

    testWidgets('3 other things can wait: opens in place', (tester) async {
      await _pump(tester, noon);
      expect(find.text('Isaac Baah was sent back'), findsNothing);
      await tester.ensureVisible(find.text('3 other things can wait'));
      await tester.tap(find.text('3 other things can wait'));
      await tester.pumpAndSettle();
      expect(find.text('Isaac Baah was sent back'), findsOneWidget);
    });
  });
}
