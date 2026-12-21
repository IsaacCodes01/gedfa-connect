import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fa/presentation/fa_player_teams_screen.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/screening/domain/screening_day.dart';
import 'package:gedfa_connect/features/screening/presentation/widgets/date_block.dart';
import 'package:gedfa_connect/features/suspensions/data/player_suspension_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// MT-c (mockup MT3): the FA's Players tab in the new look.

Team _team(String id, String name, Set<Competition> c) => Team(
  id: id,
  name: name,
  shortName: id.toUpperCase(),
  town: 'Apam',
  categories: c,
  adminUids: const ['u'],
);

final _teams = [
  _team('ast', 'Asebu Stars', {Competition.division}),
  _team('ruf', 'Royal Unique FC', {Competition.division, Competition.juvenile}),
  _team('apy', 'Apam Youth', {Competition.juvenile}),
];

Player _player(
  String id,
  String name,
  String team,
  ApprovalStatus status, {
  AgeGroup? group,
  int no = 10,
  String? code,
}) => Player(
  id: id,
  teamId: team,
  teamName: team.toUpperCase(),
  category: group == null ? Competition.division : Competition.juvenile,
  ageGroup: group,
  fullName: name,
  dob: DateTime(group == null ? 2000 : 2012),
  position: Position.cm,
  jerseyNo: no,
  status: status,
  playerCode: code,
);

final _players = [
  _player('p1', 'Kwame Mensah', 'ast', ApprovalStatus.pending, no: 9),
  _player(
    'p2',
    'Kofi Asante',
    'ast',
    ApprovalStatus.approved,
    code: 'GE26-0042',
  ),
  _player('p3', 'Yaw Boateng', 'ruf', ApprovalStatus.approved),
  _player('c1', 'Ama Kumi', 'apy', ApprovalStatus.pending, group: AgeGroup.u13),
  _player(
    'c2',
    'Esi Badu',
    'ruf',
    ApprovalStatus.approved,
    group: AgeGroup.u15,
  ),
];

Future<void> _pump(
  WidgetTester tester, {
  bool juvenile = false,
  Size size = const Size(360, 740),
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final router = GoRouter(
    initialLocation: Routes.adminPlayers,
    routes: [
      GoRoute(
        path: Routes.adminPlayers,
        builder: (_, _) => FaPlayerTeamsScreen(juvenile: juvenile),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) =>
              Stream.value(const AppUser(uid: 'me', role: UserRole.faAdmin)),
        ),
        unreadCountProvider.overrideWithValue(0),
        allTeamsProvider.overrideWith((ref) => Stream.value(_teams)),
        allPlayersProvider.overrideWith((ref) => Stream.value(_players)),
        faBansProvider.overrideWithValue(const {}),
        upcomingScreeningsProvider.overrideWith(
          (ref) => Stream.value([
            ScreeningDay(
              id: 's1',
              startsAt: DateTime(2027, 1, 9, 9),
              venue: 'Apam Park',
              groups: const [AgeGroup.u13, AgeGroup.u15],
              note: '',
              announcementId: 'x',
            ),
          ]),
        ),
      ],
      child: MaterialApp.router(
        theme: brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final juvenile in [false, true]) {
    for (final brightness in Brightness.values) {
      for (final size in const [Size(360, 740), Size(1280, 800)]) {
        testWidgets('${juvenile ? 'Juvenile' : 'Division'} fits at '
            '${size.width.toInt()} px, ${brightness.name}', (tester) async {
          await _pump(
            tester,
            juvenile: juvenile,
            size: size,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('Division: summary card, team cards with a gold edge first', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.textContaining('1 player', findRichText: true), findsWidgets);
    expect(find.text('approved'), findsOneWidget);
    expect(find.text('suspended'), findsOneWidget);
    expect(find.text('1 to review'), findsOneWidget);
    expect(find.text('Up to date'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardEdge-waiting')), findsOneWidget);
    // Teams with players to review come first
    expect(
      tester.getTopLeft(find.text('Asebu Stars')).dy,
      lessThan(tester.getTopLeft(find.text('Royal Unique FC')).dy),
    );
  });

  testWidgets('Juvenile: violet card, the next screening, "B" side ring', (
    tester,
  ) async {
    await _pump(tester, juvenile: true);
    expect(find.text('U13'), findsWidgets);
    expect(find.text('Next screening'), findsOneWidget);
    expect(find.byType(DateBlock), findsOneWidget);
    expect(find.text('U13 · 1 waiting'), findsOneWidget);
    expect(find.text('1 waiting'), findsOneWidget);
    expect(find.text('Screened'), findsOneWidget);
    // Royal Unique FC plays its juvenile matches as "Royal Unique FC B"
    expect(find.text('Royal Unique FC B'), findsOneWidget);
    expect(find.byKey(const ValueKey('bSideRing')), findsOneWidget);
  });

  testWidgets('search finds players (by name, ID or #number), then teams', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingSearchBox), findsOneWidget);

    final field = find.byKey(const ValueKey('floatingSearchField'));
    await tester.enterText(field, 'GE26');
    await tester.pump();
    expect(find.text('PLAYERS · 1'), findsOneWidget);

    await tester.enterText(field, '#9');
    await tester.pump();
    expect(find.text('PLAYERS · 1'), findsOneWidget);

    await tester.enterText(field, 'asebu');
    await tester.pump();
    expect(find.text('TEAMS · 1'), findsOneWidget);

    await tester.enterText(field, 'zzz');
    await tester.pump();
    expect(find.text('No match'), findsOneWidget);
  });
}
