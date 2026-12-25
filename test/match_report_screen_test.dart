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
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/live_log_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/match_report_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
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

import 'fake_live_logs.dart';

// 4a1: the referee's report on the screen (mockup 4a, option A)

final _kickoff = DateTime(2026, 12, 19, 15);

KitChoice _kit(KitSlot slot, Color c) => KitChoice(
  slot: slot,
  kit: Kit(primary: c, shorts: Colors.white, socks: c),
  raw: const {},
);

Fixture _match({AgeGroup? age, bool cup = false}) => Fixture(
  id: 'm1',
  season: '2026-27',
  competitionId: cup ? 'cup1' : '2026-27_division-league',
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
  late FakeLiveLogs gedfa;
  setUp(() => gedfa = FakeLiveLogs());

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
    bool live = false,
    bool cup = false,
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
        liveLogRepositoryProvider.overrideWithValue(gedfa),
        appUserProvider.overrideWith(
          (ref) => Stream.value(AppUser(uid: uid, role: UserRole.referee)),
        ),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(const LeagueSettings()),
        ),
        fixtureProvider.overrideWith(
          (ref, id) => Stream.value(_match(age: age, cup: cup)),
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
                builder: (_, _) => live
                    ? LiveLogScreen(
                        fixtureId: 'm1',
                        now: now ?? _kickoff.add(const Duration(minutes: 22)),
                      )
                    : MatchReportScreen(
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

  testWidgets('an injury has its own icon, on the timeline and the shirt', (
    tester,
  ) async {
    Finder icon(MatchGlyph g) =>
        find.byWidgetPredicate((w) => w is MatchIcon && w.glyph == g);
    await pump(tester, size: const Size(375, 1400), draft: full);
    // RUF 58' Injury, OJO 79' Head injury; the Sub button is the plain one
    expect(icon(MatchGlyph.injurySub), findsNWidgets(2));
    expect(icon(MatchGlyph.sub), findsOneWidget);
    await shot(tester, 'injury_timeline');
    await tap(tester, find.text('Card'));
    expect(inSheet(icon(MatchGlyph.injuryOff)), findsOneWidget);
    await shot(tester, 'injury_shirt');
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

  // ---------- 4a2: the live log ----------

  LiveLog logOf(
    List<MatchEvent> events, {
    Map<int, int> added = const {},
    LiveStage stage = LiveStage.first,
    DateTime? secondHalfAt,
  }) => LiveLog(
    events: {for (final e in events) e.id: e},
    addedTime: added,
    stage: stage,
    secondHalfAt: secondHalfAt,
    byName: 'Nii Boateng',
  );
  MatchEvent logged(
    int id,
    String who,
    int minute, {
    GoalKind goal = GoalKind.open,
    String? reason,
    bool card = false,
  }) => MatchEvent(
    id: id,
    type: card ? MatchEventType.card : MatchEventType.goal,
    teamId: who.substring(0, 3),
    playerId: who,
    minute: minute,
    goal: goal,
    reason: reason,
  );

  for (final b in Brightness.values) {
    for (final size in const [
      Size(320, 568),
      Size(375, 667),
      Size(1280, 760),
    ]) {
      testWidgets('the live log, ${size.width} wide, ${b.name}', (
        tester,
      ) async {
        gedfa.server = logOf(
          full.events.take(4).toList(),
          added: {0: 2},
          stage: LiveStage.second,
          secondHalfAt: _kickoff.add(const Duration(minutes: 60)),
        );
        await pump(
          tester,
          live: true,
          uid: 'r2',
          size: size,
          b: b,
          now: _kickoff.add(const Duration(minutes: 81)),
        );
        expect(find.text("Second half · 67'"), findsOneWidget);
        expect(find.text('4th official · Matchday 7'), findsOneWidget);
        expect(
          find.text(size.width < 360 ? 'Synced' : 'Saved and synced'),
          findsOneWidget,
        );
        expect(find.text('No reason yet'), findsOneWidget);
        expect(find.text('Reason needed'), findsNothing);
        expect(find.text('Full time'), findsOneWidget);
        await shot(tester, 'live_${size.width.toInt()}_${b.name}');
      });
    }
  }

  testWidgets('from the bench: a goal, a card, both halves, full time', (
    tester,
  ) async {
    await pump(tester, live: true, uid: 'r2');
    expect(find.text("First half · 23'"), findsOneWidget);
    await tap(tester, find.text('Goal'));
    await tap(tester, player('11 Yaw Sarpong'));
    // It starts on the minute being played
    await tap(tester, find.text("Add goal · 23'"));
    expect(gedfa.server!.events.values.single.playerId, 'ruf11');
    await tap(tester, find.text('Card'));
    await tap(tester, player('4 Sam Arthur'));
    expect(find.text('Reason (the referee can add it later)'), findsOneWidget);
    await shot(tester, 'live_card');
    await tap(tester, find.text("Add card · 23'"));
    expect(gedfa.server!.events, hasLength(2));

    await tap(tester, find.text('Half-time'));
    await tap(tester, inSheet(find.byTooltip('One more')));
    await tap(tester, find.text('Save · +1'));
    expect(gedfa.server!.stage, LiveStage.halfTime);
    expect(gedfa.server!.addedTime, {0: 1});
    await tap(tester, find.text('Start the second half'));
    expect(gedfa.server!.stage, LiveStage.second);
    await tap(tester, find.text('Full time'));
    await tap(tester, find.text('Save · +0'));
    expect(gedfa.server!.isFinished, isTrue);
    expect(find.text('Finished. The referee takes over'), findsOneWidget);
    // A correction after the whistle still goes through
    await tap(tester, find.text("23'").first);
    await tap(tester, find.text('Remove'));
    expect(gedfa.server!.events, hasLength(1));
  });

  testWidgets('no signal: saved on the phone, then synced by itself', (
    tester,
  ) async {
    gedfa.loseSignal();
    await pump(tester, live: true, uid: 'r2');
    await tap(tester, find.text('Goal'));
    await tap(tester, player('11 Yaw Sarpong'));
    await tap(tester, find.text("Add goal · 23'"));
    expect(find.text('Saved on this phone'), findsOneWidget);
    expect(find.text('11 Y. Sarpong'), findsOneWidget);
    gedfa.signalBack();
    await tester.pumpAndSettle();
    expect(find.text('Saved and synced'), findsOneWidget);
  });

  testWidgets('GEDFA says no: it says so, and nothing is lost', (tester) async {
    gedfa.refuse = true;
    await pump(tester, live: true, uid: 'r2');
    await tap(tester, find.text('Goal'));
    await tap(tester, player('11 Yaw Sarpong'));
    await tap(tester, find.text("Add goal · 23'"));
    expect(find.text('Not sent'), findsOneWidget);
    expect(find.text('11 Y. Sarpong'), findsOneWidget);
    expect(find.text("The last entries weren't accepted"), findsOneWidget);
    expect(find.textContaining('Check the internet'), findsNothing);
    await shot(tester, 'live_refused');
    gedfa.refuse = false;
    await tap(tester, find.text('Try again'));
    expect(find.text('Saved and synced'), findsOneWidget);
  });

  testWidgets('the live log: not the referee, not before kick-off', (
    tester,
  ) async {
    await pump(tester, live: true);
    expect(find.text('Only the 4th official'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await pump(
      tester,
      live: true,
      uid: 'r2',
      now: _kickoff.subtract(const Duration(minutes: 1)),
    );
    expect(find.text('Not yet'), findsOneWidget);
  });

  testWidgets('the report opens filled, and follows the log until touched', (
    tester,
  ) async {
    gedfa.server = logOf(
      [logged(1000, 'ruf9', 23), logged(1001, 'ojo4', 31, card: true)],
      added: {0: 2},
    );
    await pump(tester);
    expect(
      find.textContaining(
        'Filled from the live log of N. Boateng, 4th official. '
        '1 card needs a reason.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('+2 added'), findsOneWidget);
    await shot(tester, 'report_filled');
    // Still being logged: it comes in by itself
    gedfa.arrive(
      logOf([...gedfa.server!.events.values, logged(1002, 'ojo10', 50)]),
    );
    await tester.pumpAndSettle();
    expect(find.text('10 I. Donkor'), findsOneWidget);
    expect(saved(), isNull);
    // The first change makes it the referee's own
    await tap(tester, find.text('Reason needed'));
    await tap(tester, find.text('Persistent offences'));
    await tap(tester, find.text("Save card · 31'"));
    expect(saved()!.events, hasLength(3));
    expect(find.textContaining('New from the live log'), findsNothing);
  });

  for (final (size, b) in const [
    (Size(375, 667), Brightness.light),
    (Size(320, 568), Brightness.dark),
  ]) {
    testWidgets('New from the live log: Add, Add all, ${size.width} wide', (
      tester,
    ) async {
      final mine = MatchReport(
        fixtureId: 'm1',
        homeId: 'ruf',
        awayId: 'ojo',
        events: [logged(1, 'ruf11', 66)],
      );
      gedfa.server = logOf([
        logged(2000, 'ruf11', 68),
        logged(2001, 'ojo9', 77, goal: GoalKind.penalty),
        logged(2002, 'ojo5', 83, goal: GoalKind.own),
        logged(2003, 'ruf6', 85, card: true, reason: 'Delaying the restart'),
      ]);
      await pump(tester, draft: mine, size: size, b: b);
      expect(find.text('New from the live log (4)'), findsOneWidget);
      expect(find.text("You have this at 66'"), findsOneWidget);
      expect(find.text('OJO · Penalty'), findsOneWidget);
      expect(find.text('Own goal (OJO)'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget); // only the marked one
      await shot(tester, 'news_${size.width.toInt()}');
      await tap(tester, find.text('Add').at(1)); // the penalty
      expect(saved()!.events, hasLength(2));
      await tap(tester, find.text('Add all (2)'));
      expect(saved()!.events, hasLength(4));
      // What the referee has already is left for them to decide
      expect(find.text('New from the live log (1)'), findsOneWidget);
      expect(saved()!.events.first.minute, 66);
      await tap(tester, find.text('Skip'));
      expect(find.textContaining('New from the live log'), findsNothing);
      expect(saved()!.events, hasLength(4));
      expect(tester.widget<FlipScoreBoard>(find.byType(FlipScoreBoard)).score, (
        2,
        1,
      ));
    });
  }

  testWidgets('corrected in the log: Use puts it in the place of the old one', (
    tester,
  ) async {
    final first = logOf([logged(1000, 'ruf9', 23)]);
    gedfa.server = logOf([logged(1000, 'ruf10', 23)]);
    await pump(
      tester,
      draft: const MatchReport(
        fixtureId: 'm1',
        homeId: 'ruf',
        awayId: 'ojo',
      ).take(first.events.values),
    );
    expect(
      find.text("Corrected in the log. You have 9 B. Mensah, 23'"),
      findsOneWidget,
    );
    await tap(tester, find.text('Use'));
    expect(saved()!.events.single.playerId, 'ruf10');
    expect(find.textContaining('New from the live log'), findsNothing);
  });

  // ---------- 4a3: how it ended, penalties, the check ----------

  for (final (size, b, scale) in const [
    (Size(375, 667), Brightness.light, 1.0),
    (Size(320, 568), Brightness.dark, 1.4),
    (Size(1280, 760), Brightness.light, 1.0),
  ]) {
    testWidgets('to the last check, ${size.width} wide, ${b.name}', (
      tester,
    ) async {
      final name = '${size.width.toInt()}';
      await pump(tester, draft: full, size: size, b: b, textScale: scale);
      await tap(tester, find.text('Next: how it ended'));
      expect(find.text('Step 2 of 3'), findsOneWidget);
      await shot(tester, 'end_full_$name');
      await tap(tester, find.text('Abandoned'));
      expect(find.text('Pick or type a reason'), findsOneWidget);
      await tap(tester, find.text('Weather or floodlights'));
      expect(find.text('The minute goes from 1 to 90'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '64');
      await tester.pumpAndSettle();
      expect(find.text('Next: notes and check'), findsOneWidget);
      await shot(tester, 'end_abandoned_$name');
      expect(saved()!.end.minute, 64);
      // It did finish after all
      await tap(tester, find.text('Full time'));
      expect(saved()!.end.reason, isNull);
      await tap(tester, find.text('Next: notes and check'));
      expect(find.text('Step 3 of 3'), findsOneWidget);
      expect(
        find.text("OJO 4, 31': the yellow card needs a reason"),
        findsOneWidget,
      );
      expect(find.text('3:00 pm'), findsOneWidget); // the planned kick-off
      if (scale == 1) {
        // The title is whole ("Notes and ch…" on an iPhone 8 before)
        final title = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text('Notes and check'),
            matching: find.byType(RichText),
          ),
        );
        expect(title.didExceedMaxLines, isFalse);
      }
      await shot(tester, 'check_$name');
      await tap(tester, find.text('Crowd trouble'));
      await tap(tester, find.text('Type your own'));
      await tester.enterText(find.byType(TextField).first, 'A dog ran on');
      await tester.enterText(find.byType(TextField).last, 'Corner flags late.');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot(tester, 'check_notes_$name');
      final end = saved()!.end;
      expect(end.incidents, ['Crowd trouble']);
      expect(
        (end.ownIncident, end.notes),
        ('A dog ran on', 'Corner flags late.'),
      );
    });
  }

  testWidgets('the final whistle: set the time, and the check is happy', (
    tester,
  ) async {
    await pump(
      tester,
      draft: full.withEvent(
        const MatchEvent(
          id: 2,
          type: MatchEventType.card,
          teamId: 'ojo',
          playerId: 'ojo4',
          minute: 31,
          reason: 'Dissent',
        ),
      ),
    );
    await tap(tester, find.text('Next: how it ended'));
    await tap(tester, find.text('Next: notes and check'));
    expect(
      find.text('The time of the final whistle is missing'),
      findsOneWidget,
    );
    await tap(tester, find.text('Set time').last);
    await tap(tester, find.text('OK'));
    expect(find.text('Final whistle at 4:50 pm'), findsOneWidget);
    expect(find.byIcon(Icons.priority_high_rounded), findsNothing);
  });

  testWidgets('← goes back one page, not out of the report', (tester) async {
    await pump(tester, draft: full);
    await tap(tester, find.text('Next: how it ended'));
    await tap(tester, find.text('Next: notes and check'));
    await tap(tester, find.byType(BackButton));
    expect(find.text('Step 2 of 3'), findsOneWidget);
    // The phone's own Back too
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Match report'), findsOneWidget);
    expect(find.text('Next: how it ended'), findsOneWidget);
  });

  testWidgets('stopped at 20 minutes: there is a way before full time', (
    tester,
  ) async {
    await pump(tester, now: _kickoff.add(const Duration(minutes: 25)));
    expect(find.text('Done for now'), findsOneWidget);
    await tap(tester, find.text('Stopped, or not played?'));
    await tap(tester, find.text("A team didn't turn up"));
    expect(find.text('Choose the team'), findsOneWidget);
    await tap(tester, find.text('Ojobi Rangers'));
    await tap(tester, find.text('Transport'));
    await shot(tester, 'end_noshow');
    await tap(tester, find.text('Next: notes and check'));
    expect(
      find.text("Ojobi Rangers didn't turn up: Transport"),
      findsOneWidget,
    );
    expect(find.text('Times'), findsNothing);
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.byType(BackButton));
    expect(find.text('Not played'), findsOneWidget);
    expect(find.text('Next: how it ended'), findsOneWidget);
  });

  testWidgets('a cup match level after 90: extra time, then penalties', (
    tester,
  ) async {
    final level = MatchReport(
      fixtureId: 'm1',
      homeId: 'ruf',
      awayId: 'ojo',
      events: [logged(1, 'ruf9', 23), logged(2, 'ojo9', 70)],
    );
    await pump(tester, draft: level, cup: true);
    await tap(tester, find.text('Next: extra time or penalties'));
    await shot(tester, 'cup_after90');
    await tap(tester, find.text('Extra time'));
    expect(find.text('90 minutes 1–1'), findsOneWidget);
    expect(find.text('120 minutes 1–1'), findsOneWidget);
    await shot(tester, 'cup_timeline');
    await tap(tester, find.text('Next: penalties'));
    expect(find.text('After extra time 1–1'), findsOneWidget);
    await tap(tester, find.text('Ojobi Rangers kicked first'));
    expect(find.text('Kick 1: Ojobi Rangers'), findsOneWidget);
    for (final kick in ['Scored', 'Missed', 'Scored', 'Missed']) {
      await tap(tester, find.text(kick));
    }
    await shot(tester, 'cup_penalties');
    await tap(tester, find.text('Scored'));
    await tap(tester, find.text('Undo last kick'));
    expect(saved()!.end.kicks, hasLength(4));
    await tap(tester, find.text('Scored'));
    await tap(tester, find.text('Missed'));
    expect(find.text('Ojobi Rangers win 3–0 on penalties'), findsOneWidget);
    await shot(tester, 'cup_won');
    await tap(tester, find.text('Next: notes and check'));
    expect(find.text('Ojobi Rangers won 3–0 on penalties'), findsOneWidget);
  });

  testWidgets('a league match that ends level never asks', (tester) async {
    await pump(
      tester,
      draft: const MatchReport(fixtureId: 'm1', homeId: 'ruf', awayId: 'ojo'),
    );
    expect(find.text('Next: how it ended'), findsOneWidget);
    expect(find.textContaining('penalties'), findsNothing);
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
