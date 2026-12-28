import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/players/data/division_juveniles_repository.dart';
import 'package:gedfa_connect/features/players/data/player_profile_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/division_juveniles.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/screening/domain/screening_day.dart';
import 'package:gedfa_connect/features/suspensions/data/player_suspension_repository.dart';
import 'package:gedfa_connect/features/suspensions/domain/player_suspension.dart';
import 'package:gedfa_connect/features/teams/data/correction_request_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/presentation/team_home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// MT-i (mockup MT5): the team's Squad tab.

const _team = Team(
  id: 'ruf',
  name: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Ojobi',
  categories: {Competition.division, Competition.juvenile},
  adminUids: ['u'],
  requestUid: 'req',
);

Player _p(
  String id,
  int no,
  String name,
  Position pos,
  ApprovalStatus status, {
  String? code,
  Competition category = Competition.division,
  AgeGroup? group,
}) => Player(
  id: id,
  teamId: 'ruf',
  teamName: 'Royal Unique FC',
  category: category,
  ageGroup: group,
  fullName: name,
  dob: DateTime(2000),
  position: pos,
  jerseyNo: no,
  status: status,
  playerCode: code,
);

const _ok = ApprovalStatus.approved;
const _wait = ApprovalStatus.pending;
const _bad = ApprovalStatus.rejected;

/// The mockup's squad: 8 approved, 3 pending, 1 rejected (Kofi Amoah is
/// suspended), and six U15 children.
final squad = [
  _p('kwesi', 1, 'Kwesi Arthur', Position.gk, _ok, code: 'GE26-0011'),
  _p('kojo', 16, 'Kojo Mensah', Position.gk, _wait),
  _p('isaac', 4, 'Isaac Ofori', Position.rcb, _ok, code: 'GE26-0007'),
  _p('ebo', 5, 'Ebo Mensah', Position.lcb, _ok, code: 'GE26-0008'),
  _p('nana', 2, 'Nana Owusu', Position.rb, _ok, code: 'GE26-0014'),
  _p('yaw', 3, 'Yaw Asare', Position.lb, _bad),
  _p('kofi', 8, 'Kofi Amoah', Position.cm, _ok, code: 'GE26-0009'),
  _p('ato', 10, 'Ato Wilson', Position.amf, _ok, code: 'GE26-0012'),
  _p('kwame', 6, 'Kwame Dadzie', Position.dm, _wait),
  _p('boat', 9, 'Yaw Boateng', Position.st, _ok, code: 'GE26-0010'),
  _p('annan', 11, 'Kweku Annan', Position.lw, _ok, code: 'GE26-0015'),
  _p('kobby', 17, 'Kobby Arhin', Position.rw, _wait),
  for (final (id, no, name, pos, st) in [
    ('j1', 1, 'Kwabena Owusu', Position.gk, _ok),
    ('j2', 4, 'Kwesi Tetteh', Position.cb, _ok),
    ('j3', 5, 'Fiifi Quansah', Position.cb, _wait),
    ('j4', 8, 'Paa Kwesi Bentil', Position.cm, _ok),
    ('j5', 7, 'Selorm Ahia', Position.rw, _wait),
    ('j6', 9, 'Kojo Eshun', Position.st, _bad),
  ])
    _p(
      id,
      no,
      name,
      pos,
      st,
      code: st == _ok ? 'JV26-00$no' : null,
      category: Competition.juvenile,
      group: AgeGroup.u15,
    ),
];

final _ban = BanStatus(
  suspension: const PlayerSuspension(
    id: 's',
    playerId: 'kofi',
    playerName: 'Kofi Amoah',
    teamId: 'ruf',
    teamName: 'Royal Unique FC',
    season: '2026-27',
    competition: BanCompetition.division(),
    reason: BanReason.redCard,
    matches: 2,
    fixtureIds: ['a', 'b'],
  ),
  left: 2,
  toMiss: const [],
  notInCalendar: 0,
);

/// The Squad tab with [players], on a phone [width] wide.
Future<void> pumpSquad(
  WidgetTester tester, {
  double width = 360,
  Brightness brightness = Brightness.light,
  List<Player>? players,
  bool registrationOpen = true,
  TeamHomeScreen screen = const TeamHomeScreen(),
}) async {
  tester.view.physicalSize = Size(width, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
        sharedPreferencesProvider.overrideWithValue(prefs),
        myTeamProvider.overrideWith((ref) => Stream.value(_team)),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            const AppUser(uid: 'u', role: null, displayName: 'Isaac Otabil'),
          ),
        ),
        currentUserProvider.overrideWith((ref) => Stream.value(null)),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(
            LeagueSettings(playerRegistrationOpen: registrationOpen),
          ),
        ),
        teamPlayersProvider.overrideWith(
          (ref) => Stream.value(players ?? squad),
        ),
        myBansProvider.overrideWithValue({'kofi': _ban}),
        teamProfilesProvider.overrideWith(
          (ref) => Stream.value(const {
            'ato': PlayerProfile(
              playerId: 'ato',
              teamId: 'ruf',
              availability: Availability.injured,
            ),
          }),
        ),
        armbandsProvider.overrideWith(
          (ref, category) => Stream.value(
            const Armbands(captainId: 'isaac', viceCaptainId: 'kofi'),
          ),
        ),
        myCorrectionRequestProvider.overrideWith((ref) => Stream.value(null)),
        myDivisionJuvenilesProvider.overrideWith(
          (ref) => Stream.value(const DivisionJuveniles({'j2': AgeGroup.u15})),
        ),
        pinnedAnnouncementProvider.overrideWithValue(null),
        myNotificationsProvider.overrideWith((ref) => Stream.value([])),
        upcomingScreeningsProvider.overrideWith(
          (ref) => Stream.value([
            ScreeningDay(
              id: 'd',
              startsAt: DateTime.now().add(const Duration(days: 9)),
              venue: 'Apam Park',
              groups: const [AgeGroup.u15],
              note: "each child's birth certificate",
              announcementId: 'a',
            ),
          ]),
        ),
        unreadCountProvider.overrideWithValue(0),
        myAudienceProvider.overrideWithValue('team'),
      ],
      child: MaterialApp(
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _noError(WidgetTester tester) {
  final error = tester.takeException();
  expect(
    error,
    isNull,
    reason: error is FlutterError ? error.toStringDeep() : '$error',
  );
}

void main() {
  for (final b in Brightness.values) {
    for (final width in [320.0, 400.0]) {
      testWidgets('Division at $width, $b: the card, rows and pill', (
        tester,
      ) async {
        await pumpSquad(tester, width: width, brightness: b);
        _noError(tester);
        expect(find.text('Royal Unique FC · Division'), findsOneWidget);
        expect(
          find.textContaining('12 players', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('10 more to match-ready (18)'), findsOneWidget);
        expect(find.text('1 player needs correcting'), findsOneWidget);
        expect(find.text('Goalkeepers'), findsNothing); // in a rich text
        expect(
          find.textContaining('Goalkeepers', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('AWAITING FA'), findsNWidgets(3));
        expect(find.text('CORRECT IT'), findsOneWidget);
        expect(find.text('SUSPENDED · 2 LEFT'), findsOneWidget);
        // The armbands from Profiles
        expect(find.text('C'), findsOneWidget);
        expect(find.text('VC'), findsOneWidget);
        expect(find.text('Add player'), findsOneWidget);
        expect(find.text('Juveniles in the Division'), findsOneWidget);
      });
    }
  }

  testWidgets('a box shows only those players; again shows everyone', (
    tester,
  ) async {
    await pumpSquad(tester);
    await tester.tap(find.byKey(const ValueKey('squadBox-pending')));
    await tester.pumpAndSettle();
    expect(find.text('Showing pending players · '), findsOneWidget);
    expect(find.text('Kojo Mensah'), findsOneWidget);
    expect(find.text('Kwesi Arthur'), findsNothing);
    expect(find.text('1 player needs correcting'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('squadBox-pending')));
    await tester.pumpAndSettle();
    expect(find.text('Kwesi Arthur'), findsOneWidget);

    // Suspended: only Kofi Amoah
    await tester.tap(find.byKey(const ValueKey('squadBox-suspended')));
    await tester.pumpAndSettle();
    expect(find.text('Kofi Amoah'), findsOneWidget);
    expect(find.text('Ato Wilson'), findsNothing);
    await tester.tap(find.text('Show everyone'));
    await tester.pumpAndSettle();
    expect(find.text('Ato Wilson'), findsOneWidget);

    // The red card shows the players to correct
    await tester.tap(find.text('1 player needs correcting'));
    await tester.pumpAndSettle();
    expect(find.text('Yaw Asare'), findsOneWidget);
    expect(find.text('Yaw Boateng'), findsNothing);
  });

  testWidgets("HT4: opened by Home's tiles on exactly those players", (
    tester,
  ) async {
    await pumpSquad(
      tester,
      screen: const TeamHomeScreen(
        side: 'Division',
        show: SquadFilter.out,
        opened: '1',
      ),
    );
    _noError(tester);
    // Suspended by the FA, and injured in Profiles
    expect(find.text('Kofi Amoah'), findsOneWidget);
    expect(find.text('Ato Wilson'), findsOneWidget);
    expect(find.text('Kwesi Arthur'), findsNothing);

    // The next tap on Home: who can play
    await pumpSquad(
      tester,
      screen: const TeamHomeScreen(
        side: 'Division',
        show: SquadFilter.ready,
        opened: '2',
      ),
    );
    expect(find.text('Kwesi Arthur'), findsOneWidget);
    expect(find.text('Ato Wilson'), findsNothing);
    expect(find.text('Kojo Mensah'), findsNothing); // waits for the FA
    await tester.tap(find.text('Show everyone'));
    await tester.pumpAndSettle();
    expect(find.text('Ato Wilson'), findsOneWidget);

    // An age group
    await pumpSquad(
      tester,
      screen: const TeamHomeScreen(side: 'U15', opened: '3'),
    );
    expect(find.text('Royal Unique FC B · Juvenile U15'), findsOneWidget);
  });

  testWidgets('the 🔍 in the app bar finds a name, an ID or a #number', (
    tester,
  ) async {
    await pumpSquad(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'yaw');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('2 players match "yaw"', findRichText: true),
      findsOneWidget,
    );
    // MT-k: the two float under the box on a white card
    final card = find.byKey(const ValueKey('searchSuggestions'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('Yaw Asare')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('Show all 2 in the list')),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), '#10');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('1 player matches', findRichText: true),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No match'), findsOneWidget);
  });

  testWidgets('Juvenile: violet card, age pills, screening day', (
    tester,
  ) async {
    await pumpSquad(tester, width: 320);
    await tester.tap(find.text('Juvenile'));
    await tester.pumpAndSettle();
    // U13 has nobody: the picture and its button
    expect(find.text('No U13 players yet'), findsOneWidget);
    await tester.tap(find.text('U15'));
    await tester.pumpAndSettle();
    _noError(tester);
    expect(find.text('Royal Unique FC B · Juvenile U15'), findsOneWidget);
    expect(find.text('Screening day'), findsOneWidget);
    expect(find.text('2 waiting'), findsOneWidget);
    expect(find.text('SCREENING'), findsNWidgets(2));
    expect(find.text('NOT PASSED'), findsOneWidget);
    expect(find.text('Add U15 player'), findsOneWidget);
  });

  testWidgets('registration closed: the grey card and pill', (tester) async {
    await pumpSquad(tester, registrationOpen: false);
    _noError(tester);
    expect(
      find.textContaining('Registration is closed.', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Registration closed'), findsOneWidget);
  });

  testWidgets('no players yet: Build your squad', (tester) async {
    await pumpSquad(tester, players: const []);
    _noError(tester);
    expect(find.text('Build your squad'), findsOneWidget);
    expect(find.text('Add your first player'), findsOneWidget);
    expect(find.byTooltip('Search'), findsNothing);
  });
}
