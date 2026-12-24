import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/match_report_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 4a1: the referee's report on the screen (mockup 4a, option A)

final _kickoff = DateTime(2026, 12, 19, 15);

KitChoice _kit(KitSlot slot, Color c) => KitChoice(
  slot: slot,
  kit: Kit(primary: c, shorts: Colors.white, socks: c),
  raw: const {},
);

Fixture _match({AgeGroup? age}) => Fixture(
  id: 'm1',
  season: '2026-27',
  competitionId: '2026-27_division-league',
  category: age == null ? Competition.division : Competition.juvenile,
  ageGroup: age,
  round: 7,
  home: const FixtureSide(
    id: 'ruf',
    name: 'Royal Unique FC',
    shortName: 'RUF',
    colour: Colors.red,
  ),
  away: const FixtureSide(
    id: 'ojo',
    name: 'Ojobi Rangers',
    shortName: 'OJO',
    colour: Colors.white,
  ),
  kits: MatchKits(
    home: _kit(KitSlot.home, const Color(0xFFCE1126)),
    away: _kit(KitSlot.away, Colors.white),
    homeGk: _kit(KitSlot.goalkeeper, const Color(0xFF7B1FA2)),
    awayGk: _kit(KitSlot.goalkeeper, const Color(0xFFFF9800)),
  ),
  kickoffAt: _kickoff,
  venue: 'Ojobi Park',
  status: FixtureStatus.scheduled,
);

const _names = [
  'Joe Quaye', 'Eric Tetteh', 'Kojo Badu', 'Sam Arthur', 'Paul Nyarko', //
  'David Eshun', 'Frank Lamptey', 'Kwame Adu', 'Ben Mensah', 'Isaac Donkor',
  'Yaw Sarpong', 'Abu Bekoe', 'Ray Otoo', 'John Ofori', 'Mark Annan',
  'Tom Addo', 'Leo Baidoo', 'Chris Essel',
];

TeamSheet _sheet(String team) => TeamSheet(
  fixtureId: 'm1',
  teamId: team,
  category: Competition.division,
  starters: [for (var i = 1; i <= 11; i++) '$team$i'],
  bench: [for (var i = 12; i <= 18; i++) '$team$i'],
  goalkeeperId: '${team}1',
  numbers: {for (var i = 1; i <= 18; i++) '$team$i': i},
  officials: const [
    Official(role: OfficialRole.teamManager, name: 'Ama Manager', phone: ''),
    Official(role: OfficialRole.headCoach, name: 'Kofi Coach', phone: ''),
  ],
  players: {
    for (var i = 1; i <= 18; i++)
      '$team$i': SheetPlayer(
        id: '$team$i',
        name: _names[i - 1],
        position: 'CB',
        usual: i,
      ),
  },
);

void main() {
  late SharedPreferences prefs;

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(375, 667),
    Brightness b = Brightness.light,
    MatchReport? draft,
    AgeGroup? age,
    String uid = 'r1',
    DateTime? now,
    bool sheetsFail = false,
    bool calm = false,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) => Stream.value(AppUser(uid: uid, role: UserRole.referee)),
        ),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(const LeagueSettings()),
        ),
        fixtureProvider.overrideWith(
          (ref, id) => Stream.value(_match(age: age)),
        ),
        matchOfficialsProvider.overrideWith(
          (ref, id) => Stream.value(
            const MatchOfficials(
              fixtureId: 'm1',
              places: {
                OfficialPlace.referee: AppointedOfficial(
                  uid: 'r1',
                  name: 'Kwame Addo',
                ),
                OfficialPlace.fourth: AppointedOfficial(
                  uid: 'r2',
                  name: 'Nii Boateng',
                ),
              },
            ),
          ),
        ),
        teamSheetProvider.overrideWith(
          (ref, key) => sheetsFail
              ? Stream.error(Exception('offline'))
              : Stream.value(_sheet(key.$2)),
        ),
      ],
    );
    addTearDown(container.dispose);
    if (draft != null) {
      container.listen(reportDraftProvider('m1'), (_, _) {});
      await container.read(appUserProvider.future);
      await container.read(reportDraftProvider('m1').notifier).save(draft);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: b == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: calm,
              textScaler: TextScaler.linear(textScale),
            ),
            child: RepaintBoundary(key: const ValueKey('shot'), child: child),
          ),
          routerConfig: GoRouter(
            initialLocation: '/s',
            routes: [
              GoRoute(
                path: '/s',
                builder: (_, _) => MatchReportScreen(
                  fixtureId: 'm1',
                  now: now ?? _kickoff.add(const Duration(hours: 3)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  // To look at a screen: MATCH_REPORT_OUT=folder flutter test this file
  final out = Platform.environment['MATCH_REPORT_OUT'];
  Future<void> shot(WidgetTester tester, String name) async {
    if (out == null) return;
    final box = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot')),
    );
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  setUpAll(() async {
    if (out == null) return;
    for (final (family, files) in [
      ('MaterialIcons', ['MaterialIcons-Regular.otf']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(rootBundle.load('fonts/$f'));
      }
      await loader.load();
    }
  });

  MatchReport? saved() {
    final text = prefs.getString(ReportDraftNotifier.keyFor('r1', 'm1'));
    return text == null ? null : MatchReport.fromMap(jsonDecode(text));
  }

  final full = MatchReport(
    fixtureId: 'm1',
    homeId: 'ruf',
    awayId: 'ojo',
    squads: {
      'ruf': ReportSquad.fromSheet(_sheet('ruf')),
      'ojo': ReportSquad.fromSheet(_sheet('ojo')),
    },
    addedTime: const {0: 2, 1: 5},
    events: const [
      MatchEvent(
        id: 1,
        type: MatchEventType.goal,
        teamId: 'ruf',
        playerId: 'ruf9',
        minute: 23,
        assistId: 'ruf8',
      ),
      MatchEvent(
        id: 2,
        type: MatchEventType.card,
        teamId: 'ojo',
        playerId: 'ojo4',
        minute: 31,
      ),
      MatchEvent(
        id: 3,
        type: MatchEventType.goal,
        teamId: 'ojo',
        playerId: 'ojo10',
        minute: 45,
        added: 2,
        goal: GoalKind.penalty,
      ),
      MatchEvent(
        id: 4,
        type: MatchEventType.sub,
        teamId: 'ruf',
        playerId: 'ruf7',
        onId: 'ruf14',
        minute: 58,
        reason: 'Injury',
      ),
      MatchEvent(
        id: 5,
        type: MatchEventType.card,
        teamId: 'ojo',
        playerId: 'ojo4',
        minute: 71,
      ),
      MatchEvent(
        id: 6,
        type: MatchEventType.card,
        teamId: 'ruf',
        playerId: 'official-1',
        minute: 76,
        reason: 'Leaving the technical area',
      ),
      MatchEvent(
        id: 7,
        type: MatchEventType.sub,
        teamId: 'ojo',
        playerId: 'ojo9',
        onId: 'ojo12',
        minute: 79,
        reason: 'Head injury',
      ),
      MatchEvent(
        id: 8,
        type: MatchEventType.goal,
        teamId: 'ojo',
        playerId: 'ojo5',
        minute: 83,
        goal: GoalKind.own,
      ),
      MatchEvent(
        id: 9,
        type: MatchEventType.goal,
        teamId: 'ruf',
        playerId: 'ruf11',
        minute: 90,
        added: 4,
      ),
    ],
  );

  Finder inSheet(Finder f) =>
      find.descendant(of: find.byType(BottomSheet), matching: f);
  Finder player(String label) =>
      inSheet(find.bySemanticsLabel(label)).hitTestable();
  Finder minuteBox() => inSheet(find.byType(TextField)).first;
  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  for (final b in Brightness.values) {
    for (final size in const [
      Size(320, 568),
      Size(375, 667),
      Size(1280, 760),
    ]) {
      testWidgets('a full report, ${size.width} wide, ${b.name}', (
        tester,
      ) async {
        await pump(tester, size: size, b: b, draft: full);
        final board = tester.widget<FlipScoreBoard>(
          find.byType(FlipScoreBoard),
        );
        expect(board.score, (3, 1));
        expect(find.text('Reason needed'), findsOneWidget);
        expect(find.text('Second yellow card'), findsOneWidget);
        expect(find.text("90+4'"), findsOneWidget);
        expect(find.text('+2 added'), findsOneWidget);
        expect(find.text('Full time 3–1'), findsOneWidget);
        await shot(tester, 'report_${size.width.toInt()}_${b.name}');
      });
    }
  }

  testWidgets('large text on a small phone still fits', (tester) async {
    await pump(tester, size: const Size(320, 568), draft: full, textScale: 1.5);
    await tap(tester, find.text('Card'));
  });

  // GitHub, 24 Dec 2026: the ↓ ↑ minutes were wider than the shirt
  for (final scale in const [1.0, 1.5]) {
    testWidgets('subs in added time fit beside the shirts, text $scale', (
      tester,
    ) async {
      await pump(
        tester,
        size: const Size(320, 568),
        textScale: scale,
        draft: full.withEvent(
          const MatchEvent(
            id: 30,
            type: MatchEventType.sub,
            teamId: 'ruf',
            playerId: 'ruf2',
            onId: 'ruf15',
            minute: 90,
            added: 12,
          ),
        ),
      );
      await tap(tester, find.text('Card'));
      expect(inSheet(find.text("90+12'")), findsNWidgets(2));
      await shot(tester, 'sheet_card_who_$scale');
    });
  }

  testWidgets('a goal: who, type the minute, add; saved on the device', (
    tester,
  ) async {
    await pump(tester);
    expect(saved(), isNull); // looking writes nothing
    await tap(tester, find.text('Goal'));
    await shot(tester, 'sheet_who');
    await tap(tester, player('11 Yaw Sarpong'));
    await tester.enterText(minuteBox(), '95');
    await tester.pumpAndSettle();
    expect(find.text('The minute goes from 1 to 90'), findsOneWidget);
    expect(find.text('Check the entry'), findsOneWidget);
    await tester.enterText(minuteBox(), '28');
    await tester.pumpAndSettle();
    await tap(tester, inSheet(find.byTooltip('One more')));
    expect(find.text("Add goal · 29'"), findsOneWidget);
    // 90 opens the small + box
    await tester.enterText(minuteBox(), '90');
    await tester.pumpAndSettle();
    await tester.enterText(inSheet(find.byType(TextField)).at(1), '4');
    await tester.pumpAndSettle();
    await shot(tester, 'sheet_goal');
    await tap(tester, find.text("Add goal · 90+4'"));
    expect(find.text("90+4'"), findsOneWidget);
    final e = saved()!.events.single;
    expect((e.playerId, e.minute, e.added), ('ruf11', 90, 4));
    expect(find.text('Saved on this phone'), findsOneWidget);
  });

  testWidgets('tap a goal, add the assist, change it to none', (tester) async {
    await pump(tester, draft: full);
    await tap(tester, find.text("90+4'"));
    await shot(tester, 'sheet_view_goal');
    await tap(tester, find.text('Add the assist'));
    // The scorer and a player who went off at 58 can't be picked
    await tester.tap(player('11 Yaw Sarpong'), warnIfMissed: false);
    await tester.tap(player('7 Frank Lamptey'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await tap(tester, player('10 Isaac Donkor'));
    expect(saved()!.events.last.assistId, 'ruf10');
    await tap(tester, find.text("90+4'"));
    await tap(tester, find.text('Change'));
    await tap(tester, find.text('No assist'));
    expect(saved()!.events.last.assistId, isNull);
  });

  testWidgets('no assist is asked for a penalty or an own goal', (
    tester,
  ) async {
    await pump(tester, draft: full);
    for (final minute in ["45+2'", "83'"]) {
      await tap(tester, find.text(minute));
      expect(find.text('Add the assist'), findsNothing);
      await tap(tester, find.text('Close'));
    }
  });

  testWidgets('a card needs a reason, picked or typed', (tester) async {
    await pump(tester, draft: full);
    // "Reason needed" goes straight to correcting it
    await tap(tester, find.text('Reason needed'));
    expect(find.text('Pick or type a reason'), findsOneWidget);
    await shot(tester, 'sheet_card');
    await tap(tester, find.text('Type your own'));
    await tester.enterText(
      inSheet(find.byType(TextField)).last,
      'Kicked the ball away',
    );
    await tester.pumpAndSettle();
    await shot(tester, 'sheet_card_typed');
    await tap(tester, find.text("Save card · 31'"));
    expect(find.text('Kicked the ball away'), findsOneWidget);
    expect(find.text('Reason needed'), findsNothing);
  });

  testWidgets('a substitution; a head injury gives the other team one more', (
    tester,
  ) async {
    await pump(tester, draft: full);
    await tap(tester, find.text('Sub'));
    expect(
      find.text('1 of 6 substitutions used (1 extra: OJO head injury)'),
      findsOneWidget,
    );
    await tap(tester, player('2 Eric Tetteh'));
    await tap(tester, player('16 Tom Addo'));
    await tester.enterText(minuteBox(), '80');
    await tester.pumpAndSettle();
    expect(find.text("Add substitution · 80'"), findsOneWidget); // no reason
    await tap(tester, inSheet(find.text('Head injury')));
    await tap(tester, find.text('Serious injury'));
    await shot(tester, 'sheet_sub');
    await tap(tester, find.text("Add substitution · 80'"));
    final e = saved()!.events.firstWhere((e) => e.playerId == 'ruf2');
    expect((e.onId, e.reason, e.serious), ('ruf16', 'Head injury', true));
  });

  testWidgets('added time for a half; removing an event', (tester) async {
    await pump(tester, draft: full);
    await tap(tester, find.text('+5 added'));
    await tap(tester, inSheet(find.byTooltip('One more')));
    await tap(tester, find.text('Save · +6'));
    expect(saved()!.addedTime, {0: 2, 1: 6});
    await tap(tester, find.text("83'"));
    await tap(tester, find.text('Remove'));
    expect(saved()!.events, hasLength(8));
    expect(find.text("83'"), findsNothing);
  });

  testWidgets('removing a substitution marks the later goal', (tester) async {
    final broken = full
        .withEvent(
          const MatchEvent(
            id: 20,
            type: MatchEventType.goal,
            teamId: 'ruf',
            playerId: 'ruf14',
            minute: 70,
          ),
        )
        .withoutEvent(4);
    await pump(tester, draft: broken);
    expect(
      find.text("14 John Ofori was not on the pitch at 70'"),
      findsOneWidget,
    );
  });

  testWidgets('U15: added time follows 40 and 80', (tester) async {
    await pump(tester, age: AgeGroup.u15);
    await tap(tester, find.text('Goal'));
    await tap(tester, player('9 Ben Mensah'));
    await tester.enterText(minuteBox(), '45');
    await tester.pumpAndSettle();
    expect(inSheet(find.byType(TextField)), findsOneWidget);
    await tester.enterText(minuteBox(), '40');
    await tester.pumpAndSettle();
    expect(inSheet(find.byType(TextField)), findsNWidgets(2));
    await tester.enterText(minuteBox(), '85');
    await tester.pumpAndSettle();
    expect(find.text('The minute goes from 1 to 80'), findsOneWidget);
  });

  testWidgets('no signal: the names come from the draft', (tester) async {
    await pump(tester, draft: full, sheetsFail: true);
    // Both teams' number 9 has this name
    expect(find.text('9 B. Mensah'), findsNWidgets(2));
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('no signal and no draft: says so, with Try again', (
    tester,
  ) async {
    await pump(tester, sheetsFail: true);
    expect(find.text("The team sheets didn't open"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('only the main referee, and only from kick-off', (tester) async {
    await pump(tester, uid: 'r2'); // the 4th official
    expect(find.text('Only the referee'), findsOneWidget);
    await pump(tester, now: _kickoff.subtract(const Duration(minutes: 1)));
    expect(find.text('Not yet'), findsOneWidget);
    await pump(tester, now: _kickoff.add(const Duration(minutes: 50)));
    expect(find.text('Goal'), findsOneWidget);
    expect(find.text('Half-time 0–0'), findsOneWidget);
    expect(find.text('Full time 0–0'), findsNothing);
  });

  testWidgets("a draft is one person's: another referee sees none", (
    tester,
  ) async {
    await pump(tester, draft: full);
    expect(prefs.getKeys(), {'matchReportDraft_r1_m1'});
  });

  testWidgets('the laptop: tap a player, say what happened', (tester) async {
    await pump(tester, size: const Size(1280, 760), draft: full);
    await tap(tester, find.bySemanticsLabel('8 Kwame Adu'));
    await shot(tester, 'laptop_what');
    await tap(tester, inSheet(find.text('Yellow card')));
    await tap(tester, find.text('Dissent by word or action'));
    await tap(tester, find.text("Add card · 90'"));
    expect(saved()!.events, hasLength(10));
  });

  group('the number flips', () {
    Widget app(int v, {bool calm = false}) => MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: calm),
        child: Center(
          child: RepaintBoundary(
            key: const ValueKey('shot'),
            child: Material(
              color: AppColors.darkNavy,
              child: FlipNumber(value: v),
            ),
          ),
        ),
      ),
    );

    testWidgets('0 falls, 1 lands', (tester) async {
      await tester.pumpWidget(app(0));
      expect(find.text('0'), findsNWidgets(2)); // two halves
      await tester.pumpWidget(app(1));
      await tester.pump(const Duration(milliseconds: 1));
      // 1 waits behind the falling 0; the lower half is still 0
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('0'), findsNWidgets(2));
      expect(find.text('1'), findsOneWidget);
      await shot(tester, 'flip_fall');
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.text('0'), findsOneWidget);
      await shot(tester, 'flip_land');
      await tester.pumpAndSettle();
      expect(find.text('1'), findsNWidgets(2));
      expect(find.text('0'), findsNothing);
    });

    testWidgets('with reduced motion it just changes', (tester) async {
      await tester.pumpWidget(app(0, calm: true));
      await tester.pumpWidget(app(1, calm: true));
      await tester.pump();
      expect(find.text('0'), findsNothing);
    });
  });
}
