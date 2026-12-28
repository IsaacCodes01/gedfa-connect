import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/played_match.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/played_match.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/official_sheet.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/official_sheet_pdf.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/team_sheet_view_screen.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:go_router/go_router.dart';

import 'fake_live_logs.dart';
import 'fake_match_reports.dart';

// 4c2: who really played, on both team sheets and the PDF

KitChoice _kit(KitSlot slot, Color c) => KitChoice(
  slot: slot,
  kit: Kit(primary: c, shorts: Colors.white, socks: c),
  raw: const {},
);

Fixture _match({MatchResult? result, DateTime? kickoffAt}) => Fixture(
  id: 'm1',
  season: '2026-27',
  competitionId: '2026-27_division-league',
  category: Competition.division,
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
    colour: Colors.blue,
  ),
  kits: MatchKits(
    home: _kit(KitSlot.home, const Color(0xFFCE1126)),
    away: _kit(KitSlot.away, Colors.white),
    homeGk: _kit(KitSlot.goalkeeper, Colors.yellow),
    awayGk: _kit(KitSlot.goalkeeper, Colors.green),
  ),
  kickoffAt: kickoffAt ?? DateTime.now().subtract(const Duration(minutes: 70)),
  venue: 'Ojobi Park',
  status: FixtureStatus.scheduled,
  result: result,
);

const _names = [
  'George Amoah',
  'Nana Acquah',
  'Will Sackey',
  'Henry Boadu',
  'Victor Kumi',
  'Osei Darko',
  'Zak Issah',
  'Emmanuel Tetteh-Asamoah',
  'Evans Appiah',
  'Seth Yeboah',
  'Kofi Owusu',
  'Peter Gyan',
  'Ben Tawiah',
  'Dan Asare',
  'Fred Mills',
  'James Ansah',
  'Umar Saeed',
  'Leo Baidoo',
];

TeamSheet _sheet(String team) {
  final ids = [for (var i = 1; i <= 18; i++) '$team$i'];
  return TeamSheet(
    fixtureId: 'm1',
    teamId: team,
    category: Competition.division,
    starters: ids.take(11).toList(),
    bench: ids.skip(11).toList(),
    captainId: '${team}6',
    viceCaptainId: '${team}8',
    goalkeeperId: '${team}1',
    numbers: {for (var i = 1; i <= 18; i++) '$team$i': i},
    officials: const [
      Official(role: OfficialRole.teamManager, name: 'Ama Boateng', phone: ''),
      Official(role: OfficialRole.headCoach, name: 'Kofi Mensah', phone: ''),
    ],
    players: {
      for (var i = 1; i <= 18; i++)
        '$team$i': SheetPlayer(
          id: '$team$i',
          name: _names[i - 1],
          position: 'CB',
          usual: i,
          code: 'GE26-01${i.toString().padLeft(2, '0')}',
        ),
    },
    savedAt: DateTime(2026, 12, 18, 16, 12),
  );
}

var _id = 0;
MatchEvent _card(int player, int minute, CardColour c) => MatchEvent(
  id: ++_id,
  type: MatchEventType.card,
  teamId: 'ojo',
  playerId: 'ojo$player',
  minute: minute,
  card: c,
);
MatchEvent _sub(int off, int on, int minute, {String? reason}) => MatchEvent(
  id: ++_id,
  type: MatchEventType.sub,
  teamId: 'ojo',
  playerId: 'ojo$off',
  onId: 'ojo$on',
  minute: minute,
  reason: reason,
);
MatchEvent _goal(int player, int minute, [GoalKind kind = GoalKind.open]) =>
    MatchEvent(
      id: ++_id,
      type: MatchEventType.goal,
      teamId: 'ojo',
      playerId: 'ojo$player',
      minute: minute,
      goal: kind,
    );

/// Every mark once: 7 off for 13 at 46, 13 off again for 14 at 74, 9 off
/// injured for 12 at 79; 4 a second yellow at 71, 11 a red at 88; 10 two
/// goals (one a penalty), 5 an own goal.
final _report = MatchReport(
  fixtureId: 'm1',
  homeId: 'ruf',
  awayId: 'ojo',
  events: [
    _goal(10, 12),
    _card(4, 30, CardColour.yellow),
    _sub(7, 13, 46),
    _goal(10, 60, GoalKind.penalty),
    _goal(5, 65, GoalKind.own),
    _card(4, 71, CardColour.yellow),
    _sub(13, 14, 74),
    _sub(9, 12, 79, reason: ReportReasons.injury),
    _card(11, 88, CardColour.red),
  ],
);

const _sent = MatchResult(score: (home: 3, away: 2));
const _approved = MatchResult(score: (home: 3, away: 2), isApproved: true);

SentReport _paper(ReportStatus status) => SentReport(
  report: _report,
  status: status,
  refereeName: 'Eric Owusu',
  signedAt: DateTime(2026, 12, 19, 17),
  approvedAt: status == ReportStatus.approved ? DateTime(2026, 12, 20) : null,
);

final _officials = MatchOfficials(
  fixtureId: 'm1',
  places: {
    for (final p in OfficialPlace.values)
      p: AppointedOfficial(uid: p.name, name: p.label),
  },
);

/// The live log counts who asks.
class _Logs extends FakeLiveLogs {
  _Logs(super.server);
  int listened = 0;

  @override
  Stream<LiveLog?> watch(String fixtureId) {
    listened++;
    return super.watch(fixtureId);
  }
}

void main() {
  group('the marks come from the events', () {
    final team = PlayedMatch(report: _report, isFinal: true).team('ojo');
    PlayedMark mark(int i) => team.markOf('ojo$i', starter: i <= 11);

    test('P, S, and grey for who never played', () {
      expect(mark(1).tick, 'P');
      expect(mark(12).tick, 'S');
      expect(mark(15).tick, isNull);
      expect(team.isUnused(mark(15)), isTrue);
      expect(team.isUnused(mark(12)), isFalse);
      // The other team's events never mark this one
      final home = PlayedMatch(report: _report, isFinal: true).team('ruf');
      expect(home.markOf('ruf7', starter: true).off, isNull);
    });

    test('off, off injured, on, and on then off again', () {
      expect(mark(7).off!.minuteText, "46'");
      expect(mark(7).off!.isInjury, isFalse);
      expect(mark(9).off!.isInjury, isTrue);
      expect(mark(12).on!.minuteText, "79'");
      expect(mark(13).on!.minuteText, "46'");
      expect(mark(13).off!.minuteText, "74'");
    });

    test('cards and goals; an own goal is not a goal', () {
      expect(mark(4).yellow!.minuteText, "30'");
      expect(mark(4).sentOff!.minuteText, "71'");
      expect(mark(4).isSecondYellow, isTrue);
      expect(mark(11).isSecondYellow, isFalse);
      expect(mark(10).goals, 2);
      expect(mark(5).goals, 0);
      expect(mark(5).ownGoals, 1);
    });

    test('before the approval nobody is grey', () {
      const live = PlayedMatch();
      final m = live.team('ojo').markOf('ojo15', starter: false);
      expect(m.tick, isNull);
      expect(live.team('ojo').isUnused(m), isFalse);
    });

    test('the line says how it ended', () {
      String? line(MatchResult r) => PlayedMatch(
        isFinal: true,
        approvedAt: DateTime(2026, 12, 20),
        result: r,
      ).line;
      expect(
        line(_approved),
        'Played · Full time 3–2 · Report approved Sun 20 Dec',
      );
      expect(
        line(
          const MatchResult(
            score: (home: 1, away: 0),
            ending: 'abandoned',
            minute: 70,
            isApproved: true,
          ),
        ),
        "Played · Abandoned at 70', 1–0 · Report approved Sun 20 Dec",
      );
      expect(
        PlayedMatch.neverStarted(
          const MatchResult(score: (home: 0, away: 0), ending: 'noShow'),
        ),
        isTrue,
      );
    });
  });

  group('who sees what', () {
    late FakeReports reports;
    late _Logs logs;

    Future<PlayedMatch?> seen(
      UserRole role, {
      String uid = 'someone',
      MatchResult? result,
      DateTime? kickoffAt,
    }) async {
      reports = FakeReports(
        _paper(
          result?.isApproved ?? false
              ? ReportStatus.approved
              : ReportStatus.submitted,
        ),
      );
      logs = _Logs(LiveLog(events: {for (final e in _report.events) e.id: e}));
      final container = ProviderContainer(
        overrides: [
          groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
          matchReportRepositoryProvider.overrideWithValue(reports),
          liveLogRepositoryProvider.overrideWithValue(logs),
          appUserProvider.overrideWith(
            (ref) => Stream.value(AppUser(uid: uid, role: role, teamId: 'ojo')),
          ),
          fixtureProvider.overrideWith(
            (ref, id) =>
                Stream.value(_match(result: result, kickoffAt: kickoffAt)),
          ),
          matchOfficialsProvider.overrideWith(
            (ref, id) => Stream.value(_officials),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(playedMatchProvider('m1'), (_, _) {});
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      return container.read(playedMatchProvider('m1'));
    }

    test('before kick-off: P only, and nothing is asked for', () async {
      final soon = DateTime.now().add(const Duration(minutes: 30));
      for (final (role, uid) in [
        (UserRole.teamAdmin, 'club'),
        (UserRole.faAdmin, 'fa1'),
        (UserRole.referee, 'referee'),
      ]) {
        final m = await seen(role, uid: uid, kickoffAt: soon);
        expect(m, const PlayedMatch(), reason: uid);
        expect((reports.listened, logs.listened), (0, 0));
      }
    });

    test(
      'a club after kick-off: still P only, and it never asks for more',
      () async {
        for (final result in [null, _sent]) {
          final m = await seen(UserRole.teamAdmin, result: result);
          expect(m, isNotNull);
          expect(m!.report, isNull);
          expect((reports.listened, logs.listened), (0, 0));
        }
      },
    );

    test('referee, 4th official, commissioner: the live log', () async {
      for (final p in ['referee', 'fourth', 'commissioner']) {
        final m = await seen(UserRole.referee, uid: p);
        expect(m!.report!.events, hasLength(_report.events.length), reason: p);
        expect(m.isFinal, isFalse);
      }
    });

    test('an assistant and the FA: only P, the log is not asked', () async {
      for (final (role, uid) in [
        (UserRole.referee, OfficialPlace.values[1].name),
        (UserRole.faAdmin, 'fa1'),
      ]) {
        final m = await seen(role, uid: uid);
        expect(m!.report, isNull);
        expect(logs.listened, 0);
      }
    });

    test('approved: the clubs, the FA and all five officials', () async {
      for (final (role, uid) in [
        (UserRole.teamAdmin, 'club'),
        (UserRole.faAdmin, 'fa1'),
        for (final p in OfficialPlace.values) (UserRole.referee, p.name),
      ]) {
        final m = await seen(role, uid: uid, result: _approved);
        expect(m!.isFinal, isTrue, reason: uid);
        expect(m.line, contains('Full time 3–2'));
        expect(logs.listened, 0);
      }
    });

    test('a match nobody kicked off has no marks', () async {
      const gone = MatchResult(score: (home: 0, away: 0), ending: 'noShow');
      expect(await seen(UserRole.teamAdmin, result: gone), isNull);
    });
  });

  // To look at it: MATCH_REPORT_OUT=folder flutter test this file
  final out = Platform.environment['MATCH_REPORT_OUT'];

  Future<void> pump(
    WidgetTester tester,
    Size size,
    Brightness b, {
    PlayedMatch? played,
    bool isFa = true,
    String? name,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (out != null) {
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await tester.runAsync(icons.load);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
          fixtureProvider.overrideWith(
            (ref, id) => Stream.value(_match(result: _approved)),
          ),
          teamSheetProvider.overrideWith(
            (ref, key) => Stream.value(_sheet('ojo')),
          ),
          playedMatchProvider.overrideWith((ref, id) => played),
        ],
        child: RepaintBoundary(
          key: const ValueKey('shot'),
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: b == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) => TeamSheetViewScreen(
                    fixtureId: 'm1',
                    teamId: 'ojo',
                    isFa: isFa,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    if (out != null && name != null) {
      final box = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      await tester.runAsync(() async {
        final image = await box.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  }

  final done = PlayedMatch(
    report: _report,
    isFinal: true,
    approvedAt: DateTime(2026, 12, 20),
    result: _approved,
  );

  for (final b in Brightness.values) {
    testWidgets('the smallest phone, ${b.name}: every mark fits', (
      tester,
    ) async {
      await pump(
        tester,
        const Size(320, 1100),
        b,
        played: done,
        name: 'played-320-${b.name}',
      );
      expect(find.text('P'), findsNWidgets(12), reason: '11 and the key');
      expect(find.text('S'), findsNWidgets(4), reason: '3 and the key');
      expect(find.text("46'"), findsNWidgets(2));
      expect(
        find.bySemanticsLabel(RegExp("Went off injured 79'")),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp("Second yellow card 71'")),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp("Red card 88'")), findsOneWidget);
      expect(find.text('×2'), findsOneWidget);
      expect(find.textContaining('Report approved Sun 20 Dec'), findsOneWidget);
      // The FA: IDs, no positions
      expect(find.text('GE26-0104'), findsOneWidget);
      expect(find.text('CB'), findsNothing);
    });
  }

  testWidgets('a saved sheet for a club: P only, positions, a short key', (
    tester,
  ) async {
    await pump(
      tester,
      const Size(375, 1000),
      Brightness.light,
      played: const PlayedMatch(),
      isFa: false,
      name: 'played-kickoff',
    );
    expect(find.text('P'), findsNWidgets(12));
    expect(find.text('S'), findsNothing);
    expect(find.text('came on'), findsNothing);
    expect(find.text('CB'), findsNWidgets(18));
  });

  testWidgets('an approved report that would not open says so', (tester) async {
    await pump(
      tester,
      const Size(375, 1000),
      Brightness.light,
      played: const PlayedMatch(unreadable: true),
    );
    expect(find.text('Who played'), findsOneWidget);
  });

  group('the PDF', () {
    OfficialSheet paper(PlayedMatch? played) => OfficialSheet.of(
      fixture: _match(result: _approved),
      homeSheet: _sheet('ruf'),
      awaySheet: _sheet('ojo'),
      officials: _officials,
      now: DateTime.now(),
      played: played,
    );

    test('before the approval: P, and empty boxes to tick by hand', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      // Even with a live log: it is never printed
      for (final played in [
        const PlayedMatch(),
        PlayedMatch(report: _report),
      ]) {
        final s = paper(played);
        expect(s.playedNote, isNull);
        expect(s.hasMarks, isTrue);
        for (final team in s.teams) {
          expect(team.starters.map((l) => l.mark!.tick), everyElement('P'));
          expect(team.starters.map((l) => l.mark!.off), everyElement(isNull));
          expect(team.bench.map((l) => l.mark!.tick), everyElement(isNull));
          // Nobody is grey before the match
          expect(team.bench.map((l) => l.isUnused), everyElement(isFalse));
        }
      }
      final bytes = await officialSheetPdf(
        paper(const PlayedMatch()),
        fonts: await OfficialSheetFonts.load(),
        printedAt: DateTime(2026, 12, 19, 9, 5),
      );
      expect(
        RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(bytes)),
        hasLength(1),
      );
      if (out != null) File('$out/before.pdf').writeAsBytesSync(bytes);
    });

    test('a match nobody kicked off: no boxes', () {
      expect(paper(null).hasMarks, isFalse);
    });

    test('after it: the green band, the marks, still one page', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final s = paper(done);
      expect(
        s.playedNote,
        'PLAYED · Full time 3–2 · report approved by the FA, Sun 20 Dec',
      );
      expect(s.teams.last.bench[4].isUnused, isTrue);
      expect(s.teams.last.starters[6].mark!.off!.minuteText, "46'");
      final bytes = await officialSheetPdf(
        s,
        fonts: await OfficialSheetFonts.load(),
        printedAt: DateTime(2026, 12, 20, 9, 5),
      );
      expect(
        RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(bytes)),
        hasLength(1),
      );
      if (out != null) File('$out/played.pdf').writeAsBytesSync(bytes);
    });
  });
}
