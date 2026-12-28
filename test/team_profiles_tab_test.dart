import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/players/data/player_profile_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/players/presentation/team_positions_screen.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'team_squad_tab_test.dart' show squad;

/// MT-k (mockup MT7): the team's Player profiles tab, and the names that
/// float under the search box (Isaac, 21 Dec 2026).

const _team = Team(
  id: 'ruf',
  name: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Ojobi',
  categories: {Competition.division},
  adminUids: ['u'],
  requestUid: 'req',
);

/// Ebo is injured, Kweku Annan unavailable; the rest are available.
const _profiles = {
  'ebo': PlayerProfile(
    playerId: 'ebo',
    teamId: 'ruf',
    heightCm: 180,
    foot: Foot.left,
    availability: Availability.injured,
  ),
  'annan': PlayerProfile(
    playerId: 'annan',
    teamId: 'ruf',
    availability: Availability.unavailable,
  ),
  'isaac': PlayerProfile(
    playerId: 'isaac',
    teamId: 'ruf',
    heightCm: 182,
    foot: Foot.right,
  ),
};

Future<void> _pump(
  WidgetTester tester, {
  double width = 360,
  Brightness brightness = Brightness.light,
  List<Player>? players,
  Team team = _team,
}) async {
  tester.view.physicalSize = Size(width, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: Routes.teamPositions,
    routes: [
      GoRoute(
        path: Routes.teamPositions,
        builder: (_, _) => const TeamPositionsScreen(),
        routes: [
          GoRoute(
            path: 'profile/:id',
            builder: (_, state) => Scaffold(
              body: Text('Profile of ${state.pathParameters['id']}'),
            ),
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
        sharedPreferencesProvider.overrideWithValue(prefs),
        myTeamProvider.overrideWith((ref) => Stream.value(team)),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            const AppUser(uid: 'u', role: null, displayName: 'Isaac Otabil'),
          ),
        ),
        currentUserProvider.overrideWith((ref) => Stream.value(null)),
        teamPlayersProvider.overrideWith(
          (ref) => Stream.value(players ?? squad),
        ),
        teamProfilesProvider.overrideWith((ref) => Stream.value(_profiles)),
        armbandsProvider.overrideWith(
          (ref, category) => Stream.value(
            const Armbands(captainId: 'isaac', viceCaptainId: 'kofi'),
          ),
        ),
        myNotificationsProvider.overrideWith((ref) => Stream.value([])),
        unreadCountProvider.overrideWithValue(0),
        myAudienceProvider.overrideWithValue('team'),
      ],
      child: MaterialApp.router(
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        routerConfig: router,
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

Finder _inCard(String text) => find.descendant(
  of: find.byKey(const ValueKey('searchSuggestions')),
  matching: find.text(text),
);

void main() {
  for (final b in Brightness.values) {
    for (final width in [320.0, 400.0]) {
      testWidgets('Profiles at $width, $b: the card, pills and strips', (
        tester,
      ) async {
        await _pump(tester, width: width, brightness: b);
        _noError(tester);
        expect(find.text('Player profiles'), findsOneWidget);
        // 8 approved: Ebo injured, Kweku Annan unavailable → 6 can play
        expect(
          find.textContaining('6 can play', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Isaac Ofori'), findsNWidgets(2)); // captain + card
        expect(find.text('VC'), findsNWidgets(2));
        expect(find.text('AVAILABLE'), findsNWidgets(6));
        expect(find.text('INJURED'), findsOneWidget);
        expect(find.text('UNAVAILABLE'), findsOneWidget);
        expect(find.text('AWAITING FA'), findsNWidgets(3));
        expect(find.text('1.82 m · Right'), findsOneWidget);
        expect(find.text('Tap a box to show only those players.'), findsOne);
        expect(find.byTooltip('Search'), findsOneWidget);
      });
    }
  }

  testWidgets('a box shows only those players; the pills a position', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('profileBox-injured')));
    await tester.pumpAndSettle();
    expect(find.text('Ebo Mensah'), findsOneWidget);
    expect(find.text('Kwesi Arthur'), findsNothing);
    await tester.tap(find.text('Show everyone'));
    await tester.pumpAndSettle();
    expect(find.text('Kwesi Arthur'), findsOneWidget);

    await tester.tap(find.text('GK').first);
    await tester.pumpAndSettle();
    expect(find.text('Kwesi Arthur'), findsOneWidget);
    expect(find.text('Ebo Mensah'), findsNothing);
    _noError(tester);
  });

  testWidgets('search: the names float under the box; a tap opens one', (
    tester,
  ) async {
    await _pump(tester, width: 320);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('floatingSearchField')),
      'yaw',
    );
    await tester.pumpAndSettle();
    _noError(tester);
    expect(find.byKey(const ValueKey('searchSuggestions')), findsOneWidget);
    expect(_inCard('Yaw Asare'), findsOneWidget);
    expect(_inCard('Yaw Boateng'), findsOneWidget);
    expect(_inCard('Show all 2 in the list'), findsOneWidget);
    expect(_inCard('GE26-0010 · #9 · ST'), findsOneWidget);

    // Show all folds the card away; the page shows the two
    await tester.tap(_inCard('Show all 2 in the list'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('searchSuggestions')), findsNothing);
    expect(
      find.textContaining('players match', findRichText: true),
      findsOneWidget,
    );

    // Typing again brings it back; a name opens the profile
    await tester.enterText(
      find.byKey(const ValueKey('floatingSearchField')),
      '#9',
    );
    await tester.pumpAndSettle();
    expect(_inCard('Yaw Boateng'), findsOneWidget);
    expect(_inCard('Show it in the list'), findsOneWidget);
    await tester.tap(_inCard('Yaw Boateng'));
    await tester.pumpAndSettle();
    expect(find.text('Profile of boat'), findsOneWidget);
  });

  testWidgets('a club in both: Division | Juvenile, then the age pills', (
    tester,
  ) async {
    await _pump(
      tester,
      width: 320,
      team: const Team(
        id: 'ruf',
        name: 'Royal Unique FC',
        shortName: 'RUF',
        town: 'Ojobi',
        categories: {Competition.division, Competition.juvenile},
        adminUids: ['u'],
        requestUid: 'req',
      ),
    );
    expect(find.text('Division'), findsOneWidget);
    await tester.tap(find.text('Juvenile'));
    await tester.pumpAndSettle();
    _noError(tester);
    // U13 has nobody: the picture, then U15 shows its six children
    expect(find.text('No players yet'), findsOneWidget);
    await tester.tap(find.text('U15'));
    await tester.pumpAndSettle();
    _noError(tester);
    expect(find.text('Paa Kwesi Bentil'), findsOneWidget);
    expect(find.text('Kwesi Arthur'), findsNothing);
    expect(
      find.textContaining('Juvenile U15', findRichText: true),
      findsWidgets,
    );
  });

  testWidgets('no players: Add them on the Squad tab', (tester) async {
    await _pump(tester, players: const []);
    _noError(tester);
    expect(find.text('No players yet'), findsOneWidget);
    expect(find.byTooltip('Search'), findsNothing);
  });
}
