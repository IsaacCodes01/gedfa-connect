import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/notifications/domain/announcement.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/people/data/people_repository.dart';
import 'package:gedfa_connect/features/people/domain/member.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/settings/data/app_version_provider.dart';
import 'package:gedfa_connect/features/settings/domain/more_facts.dart';
import 'package:gedfa_connect/features/settings/presentation/more_screen.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/teams/data/team_profile_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SO-c: the More screen (mockup S4b, profile P1) for the team admin, the FA
/// admin and the referee, on a small phone and a laptop, light and dark.

const _team = Team(
  id: 'ruf',
  name: 'Royal Unique Football Club of Apam',
  shortName: 'RUF',
  town: 'Apam',
  categories: {Competition.division},
  adminUids: ['u'],
  requestUid: 'req',
);

const _team2 = Team(
  id: 'ast',
  name: 'Asebu Stars',
  shortName: 'AST',
  town: 'Asebu',
  categories: {Competition.division},
  adminUids: ['v'],
  requestUid: 'req2',
);

var _n = 0;
Player _player() => Player(
  id: 'p${_n++}',
  teamId: 'ruf',
  teamName: 'Royal Unique FC',
  category: Competition.division,
  fullName: 'Kwabena Mensah $_n',
  dob: DateTime(2000),
  position: Position.gk,
  jerseyNo: _n % 99 + 1,
  status: ApprovalStatus.approved,
);

KitChoice _kit(KitSlot slot) => KitChoice(
  slot: slot,
  kit: const Kit(primary: Colors.red, shorts: Colors.white, socks: Colors.red),
  raw: const {},
);

Fixture _match(String id, DateTime kickoff) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: '2026-27_division-league',
  category: Competition.division,
  round: 1,
  home: const FixtureSide(
    id: 'ruf',
    name: 'Royal Unique FC',
    shortName: 'RUF',
    colour: Colors.red,
  ),
  away: const FixtureSide(
    id: 'ast',
    name: 'Asebu Stars',
    shortName: 'AST',
    colour: Colors.green,
  ),
  kits: MatchKits(
    home: _kit(KitSlot.home),
    away: _kit(KitSlot.away),
    homeGk: _kit(KitSlot.goalkeeper),
    awayGk: _kit(KitSlot.goalkeeper),
  ),
  kickoffAt: kickoff,
  venue: 'Apam Park',
  status: FixtureStatus.scheduled,
);

Future<void> _pump(
  WidgetTester tester, {
  required UserRole role,
  Size size = const Size(360, 740),
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final soon = DateTime.now().add(const Duration(days: 4));

  final home = switch (role) {
    UserRole.teamAdmin => Routes.teamMore,
    UserRole.faAdmin => Routes.adminMore,
    UserRole.referee => Routes.refereeMore,
  };
  final router = GoRouter(
    initialLocation: home,
    routes: [GoRoute(path: home, builder: (_, _) => const MoreScreen())],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            AppUser(
              uid: 'u',
              role: role,
              teamId: role == UserRole.teamAdmin ? 'ruf' : null,
              displayName: 'Kwame Mensah-Bonsu Asante',
              email: 'kwame.mensah@example.com',
            ),
          ),
        ),
        currentUserProvider.overrideWith((ref) => Stream.value(null)),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        appVersionProvider.overrideWith((ref) async => '1.0.0 (12)'),
        // Team
        myTeamProvider.overrideWith((ref) => Stream.value(_team)),
        myTeamDetailsProvider.overrideWith((ref) => Stream.value(null)),
        teamPlayersProvider.overrideWith(
          (ref) => Stream.value([for (var i = 0; i < 24; i++) _player()]),
        ),
        myFixturesProvider.overrideWith(
          (ref) => Stream.value([_match('m1', soon)]),
        ),
        feeSummaryProvider.overrideWith(
          (ref, uid) =>
              Stream.value(const FeeSummary(confirmed: 600, fee: 1000)),
        ),
        // FA
        allTeamsProvider.overrideWith(
          (ref) => Stream.value(const [_team, _team2]),
        ),
        allPlayersProvider.overrideWith(
          (ref) => Stream.value([for (var i = 0; i < 12; i++) _player()]),
        ),
        seasonTotalsProvider.overrideWith(
          (ref) => Stream.value(const {'req': 1000, 'req2': 200}),
        ),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(const LeagueSettings()),
        ),
        myAnnouncementsProvider.overrideWith(
          (ref) => Stream.value([
            Announcement(
              id: 'a1',
              title: 'Fixtures out',
              body: '…',
              to: Audience.everyone,
              important: false,
              pinned: false,
              createdBy: 'u',
              createdByName: 'Ama Owusu',
              createdAt: DateTime.now().subtract(const Duration(days: 2)),
            ),
          ]),
        ),
        membersProvider.overrideWith(
          (ref) => Stream.value(const [
            Member(
              uid: 'a',
              role: UserRole.faAdmin,
              name: 'Ama Owusu',
              email: 'a@x',
            ),
            Member(
              uid: 'b',
              role: UserRole.referee,
              name: 'Kofi Boateng',
              email: 'b@x',
            ),
            Member(
              uid: 'c',
              role: UserRole.referee,
              name: 'Esi Appiah',
              email: 'c@x',
            ),
            Member(
              uid: 'd',
              role: UserRole.referee,
              name: 'Yaw Darko',
              email: 'd@x',
            ),
          ]),
        ),
        // Referee
        myAppointmentsProvider.overrideWith((ref) => Stream.value(const {})),
        seasonFixturesProvider.overrideWith((ref) => Stream.value(const [])),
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
  await tester.pump(); // things that wait for the team (its fee) arrive
}

void main() {
  group('SO-c More screen', () {
    for (final role in UserRole.values) {
      for (final b in Brightness.values) {
        testWidgets('${role.label}, small phone, ${b.name}: fits', (
          tester,
        ) async {
          await _pump(tester, role: role, brightness: b);
          expect(tester.takeException(), isNull);
          expect(find.text('Kwame Mensah-Bonsu Asante'), findsOneWidget);
          expect(find.text(role.label.toUpperCase()), findsOneWidget);
          await tester.scrollUntilVisible(find.text('Log out'), 300);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('${role.label}, laptop: fits', (tester) async {
        await _pump(tester, role: role, size: const Size(1280, 900));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('team: facts and the four tiles say something useful', (
      tester,
    ) async {
      await _pump(tester, role: UserRole.teamAdmin);
      expect(find.text('24'), findsOneWidget); // players
      expect(find.text('Division'), findsOneWidget);
      expect(find.text('Team profile'), findsOneWidget);
      expect(find.text('GH₵ 400 left'), findsOneWidget);
      expect(find.text('600 of 1,000 paid'), findsOneWidget);
      expect(find.text('60%'), findsOneWidget);
      expect(find.text('Data saver off'), findsOneWidget);
      // MS-d: Help & contact is a real page now
      expect(find.text('Coming soon'), findsNothing);
      expect(find.text("Guides, the FA's phone and email"), findsOneWidget);
      expect(find.text('Royal Unique Football Club of Apam'), findsOneWidget);
    });

    testWidgets('FA: announcements, fees, people and settings tiles', (
      tester,
    ) async {
      await _pump(tester, role: UserRole.faAdmin);
      expect(
        find.textContaining('2 days ago', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('1 of 2 teams', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('1 official · 3 referees'), findsOneWidget);
      expect(find.text('Registration open'), findsOneWidget);
      expect(find.text('Gomoa East DFA'), findsOneWidget);
    });

    testWidgets('referee: four tiles like everyone else, no rows', (
      tester,
    ) async {
      await _pump(tester, role: UserRole.referee);
      expect(find.text('coming up'), findsOneWidget);
      expect(find.text('Team profile'), findsNothing);
      expect(find.text('Announcements'), findsNothing);
      expect(find.text('YOUR APP'), findsOneWidget);
      expect(find.byType(ShortcutTile), findsNWidgets(4));
      await tester.scrollUntilVisible(find.text('Powered by IQOLabs'), 300);
      expect(find.text('League rules'), findsOneWidget);
      expect(find.text('Version 1.0.0 (12)'), findsOneWidget);
      expect(find.text('Coming soon'), findsOneWidget); // League rules
      expect(find.byType(MoreRow), findsNothing);
    });
  });

  group('MoreFacts', () {
    final now = DateTime(2026, 12, 21, 10);

    test('the next scheduled match from now on', () {
      final past = _match('a', now.subtract(const Duration(days: 1)));
      final later = _match('b', now.add(const Duration(days: 9)));
      final sooner = _match('c', now.add(const Duration(days: 2)));
      expect(MoreFacts.nextMatch([past, later, sooner], now)?.id, 'c');
      expect(MoreFacts.nextMatch([past], now), isNull);
    });

    test('competition label', () {
      expect(MoreFacts.competitionLabel({Competition.division}), 'Division');
      expect(MoreFacts.competitionLabel({Competition.juvenile}), 'Juvenile');
      expect(
        MoreFacts.competitionLabel({
          Competition.division,
          Competition.juvenile,
        }),
        'Both',
      );
    });

    test('teams fully paid', () {
      expect(
        MoreFacts.teamsFullyPaid(
          const [_team, _team2],
          const {'req': 1000, 'req2': 999},
          1000,
        ),
        1,
      );
    });

    test('when an announcement was sent', () {
      String date(DateTime d) => '${d.day}/${d.month}';
      expect(MoreFacts.whenSent(now, now, date), 'today');
      expect(
        MoreFacts.whenSent(now.subtract(const Duration(days: 1)), now, date),
        'yesterday',
      );
      expect(
        MoreFacts.whenSent(now.subtract(const Duration(days: 3)), now, date),
        '3 days ago',
      );
      expect(MoreFacts.whenSent(DateTime(2026, 11, 5), now, date), '5/11');
    });
  });
}
