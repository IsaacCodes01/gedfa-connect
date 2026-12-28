// HT3: a juvenile club's age groups (mockup "Age groups").
// To look at the screens: AGE_GROUPS_OUT=folder flutter test this file
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/fa/presentation/fa_request_review_screen.dart';
import 'package:gedfa_connect/features/fa/presentation/fa_team_changes_screen.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/data/age_groups_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_correction_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_profile_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/juvenile_groups.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/domain/team_change.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';
import 'package:gedfa_connect/features/teams/presentation/team_profile_screen.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/age_group_chips.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/competition_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _both = {Competition.division, Competition.juvenile};
const _u13u17 = [AgeGroup.u13, AgeGroup.u17];

const _kit = Kit(primary: Colors.red, shorts: Colors.white, socks: Colors.red);

const _team = Team(
  id: 'royal-unique-fc',
  name: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Ojobi',
  categories: _both,
  adminUids: ['u'],
  requestUid: 'u',
  juvenileCategories: _u13u17,
);

const _details = TeamRequest(
  uid: 'u',
  teamName: 'Royal Unique FC',
  shortName: 'RUF',
  town: 'Ojobi',
  homeGround: 'Ojobi Park',
  homeKit: _kit,
  awayKit: _kit,
  goalkeeperKit: _kit,
  officials: [],
  status: ApprovalStatus.approved,
  categories: _both,
  juvenileCategories: _u13u17,
  teamId: 'royal-unique-fc',
);

Player _child(int n, AgeGroup group, {bool notEligible = false}) => Player(
  id: '${group.label}-$n',
  teamId: _team.id,
  teamName: _team.name,
  category: Competition.juvenile,
  fullName: 'Child $n',
  dob: DateTime(2014),
  position: Position.gk,
  jerseyNo: n % 99 + 1,
  status: notEligible ? ApprovalStatus.rejected : ApprovalStatus.approved,
  ageGroup: group,
  notEligible: notEligible,
);

const _us = FixtureSide(
  id: 'royal-unique-fc',
  name: 'Royal Unique FC B',
  shortName: 'RUF B',
  colour: Colors.red,
);
const _them = FixtureSide(
  id: 'fetteh',
  name: 'Fetteh Youth',
  shortName: 'FYF',
  colour: Colors.blue,
);

Fixture _match(
  String id,
  AgeGroup group, {
  FixtureStatus status = FixtureStatus.scheduled,
}) {
  KitChoice kit(KitSlot slot) =>
      KitChoice(slot: slot, kit: _kit, raw: const {});
  return Fixture(
    id: id,
    season: '2026-27',
    competitionId: '2026-27_juvenile-league',
    category: Competition.juvenile,
    ageGroup: group,
    round: 1,
    home: _us,
    away: _them,
    kits: MatchKits(
      home: kit(KitSlot.home),
      away: kit(KitSlot.away),
      homeGk: kit(KitSlot.goalkeeper),
      awayGk: kit(KitSlot.goalkeeper),
    ),
    kickoffAt: DateTime(2027),
    venue: 'Ojobi Park',
    status: status,
  );
}

class _User extends Fake implements User {
  @override
  String get uid => 'u';
  @override
  String? get displayName => 'Ama';
}

/// Remembers what the club asked for.
class _Changes extends Fake implements TeamChangeRepository {
  _Changes({this.error});

  final Object? error;
  List<AgeGroup>? asked;

  @override
  Future<void> ask({
    required String teamId,
    required TeamDetails team,
    required TeamChangeKind kind,
    required String to,
    required String reason,
    required String askedBy,
    String? askedByName,
    String? toShortName,
    String? juvenileName,
    String? juvenileShortName,
    List<AgeGroup> ageGroups = const [],
  }) async {
    if (error case final e?) throw e;
    expect(kind, TeamChangeKind.ageGroups);
    asked = ageGroups;
  }
}

/// Remembers what the FA saved.
class _Groups extends Fake implements AgeGroupsRepository {
  List<AgeGroup>? saved;

  @override
  Future<void> change(Team team, List<AgeGroup> to) async => saved = to;
}

TeamChange _asked({
  List<String> from = const ['U13', 'U17'],
  List<String> to = const ['U13', 'U15', 'U17'],
}) => TeamChange.fromMap('royal-unique-fc_ageGroups', {
  'teamId': _team.id,
  'teamName': _team.name,
  'kind': 'ageGroups',
  'from': from,
  'to': to,
  'reason': '',
  'askedByName': 'Ama',
  'status': 'pending',
});

Future<void> _picture(WidgetTester tester, String? name) async {
  final out = Platform.environment['AGE_GROUPS_OUT'];
  if (out == null || name == null) return;
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('picture')),
  );
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  double width = 360,
  Brightness look = Brightness.light,
  Team team = _team,
  Set<AgeGroup> published = const {},
  List<Player>? players,
  List<Fixture> matches = const [],
  List<TeamChange> changes = const [],
  _Changes? repository,
  _Groups? groups,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final children =
      players ??
      [
        for (var i = 0; i < 14; i++) _child(i, AgeGroup.u13),
        for (var i = 0; i < 20; i++) _child(i, AgeGroup.u17),
      ];
  final details = TeamRequest(
    uid: _details.uid,
    teamName: _details.teamName,
    shortName: _details.shortName,
    town: _details.town,
    homeGround: _details.homeGround,
    homeKit: _kit,
    awayKit: _kit,
    goalkeeperKit: _kit,
    officials: const [],
    status: ApprovalStatus.approved,
    categories: team.categories,
    juvenileCategories: team.juvenileCategories,
    teamId: team.id,
  );
  final router = GoRouter(
    initialLocation: Routes.teamMore,
    routes: [GoRoute(path: Routes.teamMore, builder: (_, _) => page)],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            AppUser(uid: 'u', role: UserRole.teamAdmin, teamId: team.id),
          ),
        ),
        authStateProvider.overrideWith((ref) => Stream.value(_User())),
        myTeamProvider.overrideWith((ref) => Stream.value(team)),
        myTeamDetailsProvider.overrideWith((ref) => Stream.value(details)),
        teamDetailsProvider.overrideWith((ref, id) => Stream.value(details)),
        teamRequestByUidProvider.overrideWith(
          (ref, uid) => Stream.value(details),
        ),
        teamByIdProvider.overrideWith((ref, id) => Stream.value(team)),
        allTeamsProvider.overrideWith((ref) => Stream.value([team])),
        teamCorrectionsProvider.overrideWith(
          (ref, id) => Stream.value(const []),
        ),
        myTeamChangesProvider.overrideWith((ref) => Stream.value(changes)),
        myHomeGroundProvider.overrideWith((ref) => Stream.value(null)),
        homeGroundProvider.overrideWith((ref, id) => Stream.value(null)),
        allTeamChangesProvider.overrideWith((ref) => Stream.value(changes)),
        teamPlayersProvider.overrideWith((ref) => Stream.value(children)),
        allPlayersProvider.overrideWith((ref) => Stream.value(children)),
        myFixturesProvider.overrideWith((ref) => Stream.value(matches)),
        seasonFixturesProvider.overrideWith((ref) => Stream.value(matches)),
        publishedGroupsProvider.overrideWith((ref) => Stream.value(published)),
        teamChangeRepositoryProvider.overrideWithValue(
          repository ?? _Changes(),
        ),
        if (groups != null)
          ageGroupsRepositoryProvider.overrideWithValue(groups),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: look == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
        routerConfig: router,
        builder: (_, child) =>
            RepaintBoundary(key: const ValueKey('picture'), child: child),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
  expect(tester.takeException(), isNull);
}

bool _on(WidgetTester tester, String group) => tester
    .widget<AgeGroupChips>(find.byType(AgeGroupChips))
    .chosen
    .any((g) => g.label == group);

/// Taps the big box of [group], not the pill "Juvenile U13".
Future<void> _tapGroup(WidgetTester tester, String group) async {
  await tester.tap(
    find.descendant(of: find.byType(AgeGroupChips), matching: find.text(group)),
  );
  await tester.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester tester, String button) async {
  final row = find.ancestor(
    of: find.byType(CompetitionPills),
    matching: find.byType(InkWell),
  );
  expect(row, findsNothing); // the row itself does nothing
  await tester.ensureVisible(find.byType(CompetitionPills));
  await tester.pumpAndSettle();
  final y = tester.getCenter(find.byType(CompetitionPills)).dy;
  final buttons = find.text(button);
  final at = [
    for (var i = 0; i < buttons.evaluate().length; i++)
      tester.getCenter(buttons.at(i)),
  ]..sort((a, b) => (a.dy - y).abs().compareTo((b.dy - y).abs()));
  await tester.tapAt(at.first);
  await tester.pumpAndSettle();
}

void main() {
  group('the club\'s age groups (pure)', () {
    test(
      'an old juvenile club plays in all three, a Division club in none',
      () {
        Team team(Map<String, dynamic> data) => Team.fromMap('t', data);
        expect(
          team({
            'categories': ['juvenile'],
          }).ageGroups,
          AgeGroup.values,
        );
        expect(
          team({
            'categories': ['division'],
          }).ageGroups,
          isEmpty,
        );
        expect(
          team({
            'categories': ['division', 'juvenile'],
            'juvenileCategories': ['U17', 'U13'],
          }).ageGroups,
          _u13u17,
        );
      },
    );

    test(
      'the registration sends what was ticked, nothing for the Division',
      () {
        expect(_details.toEditableMap()['juvenileCategories'], ['U13', 'U17']);
        final division = TeamRequest.fromMap('u', {
          'categories': ['division'],
        });
        expect(division.toEditableMap()['juvenileCategories'], isNull);
      },
    );

    test('"U13", "U13 and U17", "U13, U15 and U17"', () {
      expect(JuvenileGroups.text(const [AgeGroup.u13]), 'U13');
      expect(JuvenileGroups.text(_u13u17.reversed), 'U13 and U17');
      expect(JuvenileGroups.text(AgeGroup.values), 'U13, U15 and U17');
    });

    test('a child too old for the tab goes up to a group the club has', () {
      const season = '2026-27';
      AgeGroup? group(int born, AgeGroup tab, List<AgeGroup> entered) =>
          AgeGroup.registerIn(
            DateTime(born),
            tab,
            season: season,
            entered: entered,
          );
      expect(group(2012, AgeGroup.u13, AgeGroup.values), AgeGroup.u15);
      expect(group(2012, AgeGroup.u13, _u13u17), AgeGroup.u17);
      expect(group(2012, AgeGroup.u13, const [AgeGroup.u13]), isNull);
      expect(group(2014, AgeGroup.u13, _u13u17), AgeGroup.u13);
      expect(group(2005, AgeGroup.u13, AgeGroup.values), isNull);
    });

    test(
      'published: only what "Make the season" wrote, each group by itself',
      () {
        expect(
          JuvenileGroups.publishedIn([
            _match('2026-27_juvenile-league_U15_md1_a_v_b', AgeGroup.u15),
            _match('byHand', AgeGroup.u13),
          ]),
          {AgeGroup.u15},
        );
      },
    );

    test('players and matches keep a group in; cancelled ones do not', () {
      final use = AgeGroupUse.of(
        _team.id,
        players: [
          _child(1, AgeGroup.u13),
          _child(2, AgeGroup.u15, notEligible: true),
        ],
        matches: [
          _match('a', AgeGroup.u17),
          _match('b', AgeGroup.u15, status: FixtureStatus.cancelled),
        ],
      );
      String? why(AgeGroup g, {bool entered = true}) => whyGroupIsFixed(
        g,
        entered: entered,
        published: const {},
        use: use[g]!,
      );
      expect(why(AgeGroup.u13), "U13 has 1 player, so it can't be taken out.");
      expect(why(AgeGroup.u17), "U17 has 1 match, so it can't be taken out.");
      expect(why(AgeGroup.u15), isNull);
      expect(why(AgeGroup.u13, entered: false), isNull);
      expect(
        whyGroupIsFixed(
          AgeGroup.u15,
          entered: false,
          published: const {AgeGroup.u15},
        ),
        "The U15 season is published, so U15 can't be added.",
      );
    });

    test('a request: from, to and the short lines', () {
      final change = _asked(to: ['U15', 'U13']);
      expect(change.fromGroups, _u13u17);
      expect(change.toGroups, [AgeGroup.u13, AgeGroup.u15]);
      expect(change.allGroups, AgeGroup.values);
      expect(change.summary, 'Juvenile age groups → U13 and U15');
      expect(change.fromCompetitions, isEmpty);
    });

    test('"Add Juvenile" from before HT3 means all three', () {
      TeamChange add(Map<String, dynamic> more) => TeamChange.fromMap('c', {
        'kind': 'competition',
        'to': 'juvenile',
        'from': ['division'],
        ...more,
      });
      expect(add({}).toGroups, AgeGroup.values);
      expect(add({}).saysAgeGroups, isFalse);
      final one = add({
        'juvenileCategories': ['U15'],
      });
      expect(one.toGroups, [AgeGroup.u15]);
      expect(one.summary, 'Add Juvenile (U15)');
    });

    test('Home and Fixtures: a saved age group the club left shows all', () {
      const saved = MatchView(
        competition: Competition.juvenile,
        ageGroup: AgeGroup.u15,
      );
      expect(saved.within(_u13u17).ageGroup, isNull);
      expect(saved.within(_u13u17).competition, Competition.juvenile);
      expect(saved.within(AgeGroup.values).ageGroup, AgeGroup.u15);
    });
  });

  group('registration, step 1', () {
    Future<GlobalKey<FormState>> pump(
      WidgetTester tester, {
      Set<Competition> competitions = const {Competition.division},
      Set<AgeGroup> groups = const {},
      double width = 360,
      Brightness look = Brightness.light,
      String? picture,
    }) async {
      final form = GlobalKey<FormState>();
      await _pump(
        tester,
        Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Form(
                    key: form,
                    child: CompetitionPicker(
                      initialValue: (
                        competitions: competitions,
                        groups: groups,
                      ),
                      onChanged: (_) {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        width: width,
        look: look,
      );
      await _picture(tester, picture);
      return form;
    }

    testWidgets('Division only: no question', (tester) async {
      final form = await pump(tester, picture: 'reg-division');
      expect(find.byType(AgeGroupQuestion), findsNothing);
      expect(
        find.text('Your club will play in the Third Division.'),
        findsOneWidget,
      );
      expect(form.currentState!.validate(), isTrue);
    });

    testWidgets('Juvenile asks; nothing picked is red and stops Next', (
      tester,
    ) async {
      final form = await pump(tester);
      await tester.tap(find.text('Juvenile'));
      await tester.pump();
      await _picture(tester, 'reg-nothing');
      expect(find.text('Which age groups do you have?'), findsOneWidget);
      expect(find.text(noAgeGroupText), findsOneWidget);
      expect(form.currentState!.validate(), isFalse);

      await _tapGroup(tester, 'U15');
      expect(find.text(noAgeGroupText), findsNothing);
      expect(
        find.text('Your club will have a senior side and a U15 side.'),
        findsOneWidget,
      );
      expect(form.currentState!.validate(), isTrue);

      await _tapGroup(tester, 'U13');
      expect(
        find.text('Your club will have a senior side and U13 and U15 sides.'),
        findsOneWidget,
      );
      // A tap on an age group never unticks the Juvenile card
      expect(find.byType(AgeGroupQuestion), findsOneWidget);
    });

    testWidgets('no competition at all', (tester) async {
      final form = await pump(tester);
      await tester.tap(find.text('Division'));
      await tester.pump();
      expect(form.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Choose at least one competition.'), findsOneWidget);
    });

    for (final (name, width, look) in [
      ('all-light', 360.0, Brightness.light),
      ('all-dark', 360.0, Brightness.dark),
      ('all-320', 320.0, Brightness.light),
      ('all-laptop', 1280.0, Brightness.light),
    ]) {
      testWidgets('all three fit: $name', (tester) async {
        await pump(
          tester,
          competitions: _both,
          groups: AgeGroup.values.toSet(),
          width: width,
          look: look,
          picture: 'reg-$name',
        );
        expect(find.text('13 or under'), findsOneWidget);
        expect(
          find.text(
            'Your club will have a senior side and U13, U15 and U17 sides.',
          ),
          findsOneWidget,
        );
      });
    }
  });

  group('Team profile', () {
    testWidgets('one pill per age group; the sheet asks GEDFA', (tester) async {
      final changes = _Changes();
      await _pump(tester, const TeamProfileScreen(), repository: changes);
      expect(find.text('Juvenile U13'), findsOneWidget);
      expect(find.text('Juvenile U15'), findsNothing);
      expect(find.text('Juvenile U17'), findsOneWidget);
      expect(find.text('"B" · U13, U17'), findsOneWidget);
      await tester.ensureVisible(find.byType(CompetitionPills));
      await _picture(tester, 'profile');

      await _openSheet(tester, 'Ask');
      expect(
        find.text('Now: U13 and U17. Tick what it should be.'),
        findsOneWidget,
      );
      expect(find.text('14 players'), findsOneWidget);
      expect(find.text('new'), findsOneWidget);
      expect(find.text('Until the season is published'), findsOneWidget);

      // The same as now: nothing to ask
      await tester.tap(find.text('Ask GEDFA'));
      await tester.pumpAndSettle();
      expect(changes.asked, isNull);

      // U13 has players: it says why, and stays in
      await _tapGroup(tester, 'U13');
      expect(
        find.text("U13 has 14 players, so it can't be taken out."),
        findsOneWidget,
      );
      expect(_on(tester, 'U13'), isTrue);

      await _tapGroup(tester, 'U15');
      await _picture(tester, 'profile-sheet');
      await tester.tap(find.text('Ask GEDFA'));
      await tester.pumpAndSettle();
      expect(changes.asked, AgeGroup.values);
      expect(find.byType(AgeGroupChips), findsNothing);
      await tester.pump(const Duration(seconds: 5)); // the toast leaves
    });

    testWidgets('U15 published: fixed by itself, the others still change', (
      tester,
    ) async {
      await _pump(
        tester,
        const TeamProfileScreen(),
        published: {AgeGroup.u15},
        players: const [],
        look: Brightness.dark,
        width: 320,
      );
      await _openSheet(tester, 'Ask');
      expect(find.text('U15 is fixed'), findsOneWidget);
      await _tapGroup(tester, 'U15');
      expect(_on(tester, 'U15'), isFalse);
      expect(
        find.text("The U15 season is published, so U15 can't be added."),
        findsOneWidget,
      );
      await _tapGroup(tester, 'U13');
      expect(_on(tester, 'U13'), isFalse);
      await _picture(tester, 'profile-sheet-published');
      // The last one out: at least one stays
      await _tapGroup(tester, 'U17');
      expect(find.text(noAgeGroupText), findsOneWidget);
    });

    testWidgets('a failed send keeps the sheet and says why', (tester) async {
      await _pump(
        tester,
        const TeamProfileScreen(),
        repository: _Changes(error: Exception('x')),
      );
      await _openSheet(tester, 'Ask');
      await _tapGroup(tester, 'U15');
      await tester.tap(find.text('Ask GEDFA'));
      await tester.pumpAndSettle();
      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      expect(_on(tester, 'U15'), isTrue);
    });

    testWidgets('a request still waiting: the gold note, no second one', (
      tester,
    ) async {
      await _pump(tester, const TeamProfileScreen(), changes: [_asked()]);
      expect(find.text('Juvenile age groups pending'), findsOneWidget);
      await _openSheet(tester, 'Ask');
      expect(find.byType(AgeGroupChips), findsNothing);
      expect(find.textContaining('has not answered'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a Juvenile-only club can ask, and add the Division', (
      tester,
    ) async {
      await _pump(
        tester,
        const TeamProfileScreen(),
        team: const Team(
          id: 'royal-unique-fc',
          name: 'Royal Unique FC',
          shortName: 'RUF',
          town: 'Ojobi',
          categories: {Competition.juvenile},
          adminUids: ['u'],
        ),
      );
      expect(find.text('Juvenile U15'), findsOneWidget); // an old club
      expect(find.text('Add Division'), findsOneWidget);
      await _openSheet(tester, 'Ask');
      expect(find.byType(AgeGroupChips), findsOneWidget);
    });
  });

  group('the FA', () {
    for (final look in Brightness.values) {
      testWidgets('answers: Now, New, Reject and Approve, ${look.name}', (
        tester,
      ) async {
        await _pump(
          tester,
          FaTeamChangesScreen(teamId: _team.id),
          changes: [_asked()],
          look: look,
        );
        await _picture(tester, 'fa-answers-${look.name}');
        expect(find.text('Juvenile age groups'), findsOneWidget);
        expect(find.text('U15 added'), findsOneWidget);
        expect(find.text('Waiting'), findsOneWidget);
        expect(find.text('U13'), findsNWidgets(2));
        await tester.tap(find.text('Approve'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('will play in U13, U15 and U17'),
          findsOneWidget,
        );
      });
    }

    testWidgets('sees what goes out too, on a 320 px phone', (tester) async {
      await _pump(
        tester,
        FaTeamChangesScreen(teamId: _team.id),
        changes: [
          _asked(to: ['U15']),
        ],
        width: 320,
      );
      expect(find.text('U13 taken out'), findsOneWidget);
      expect(find.text('U17 taken out'), findsOneWidget);
    });

    testWidgets('changes them itself on the team page', (tester) async {
      final groups = _Groups();
      await _pump(
        tester,
        const FaRequestReviewScreen(uid: 'u'),
        groups: groups,
        players: const [],
      );
      expect(find.text('Juvenile U13'), findsOneWidget);
      await _openSheet(tester, 'Change');
      await _picture(tester, 'fa-changes');
      await _tapGroup(tester, 'U13');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(groups.saved, [AgeGroup.u17]);
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
