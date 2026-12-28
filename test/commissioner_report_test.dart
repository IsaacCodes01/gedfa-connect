import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/widgets/answer_boxes.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_facts.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/commissioner_report_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/commissioner_card.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/player_checks/data/player_check_repository.dart';
import 'package:gedfa_connect/features/player_checks/domain/player_check.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_live_logs.dart';
import 'fake_match_reports.dart';

// 4d3 The commissioner's report (mockup 4d-commissioner-form.html)
// To look at the screens: COMMISSIONER_OUT=folder flutter test this file

final _kickoff = DateTime(2027, 1, 9, 15);
DateTime _at(int hour, int minute) => DateTime(2027, 1, 9, hour, minute);

KitChoice _kit(KitSlot slot, Color c) => KitChoice(
  slot: slot,
  kit: Kit(primary: c, shorts: Colors.white, socks: c),
  raw: const {},
);

Fixture _match({
  String id = 'm1',
  String venue = 'Ojobi Park',
  MatchResult? result,
  FixtureStatus status = FixtureStatus.scheduled,
}) => Fixture(
  id: id,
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
    colour: Colors.green,
  ),
  kits: MatchKits(
    home: _kit(KitSlot.home, const Color(0xFF5B2A86)),
    away: _kit(KitSlot.away, const Color(0xFF6B4226)),
    homeGk: _kit(KitSlot.goalkeeper, Colors.orange),
    awayGk: _kit(KitSlot.goalkeeper, Colors.blue),
  ),
  kickoffAt: _kickoff,
  venue: venue,
  status: status,
  result: result,
);

const _me = AppointedOfficial(uid: 'c1', name: 'Efua Quansah');
const _all = MatchOfficials(
  fixtureId: 'm1',
  places: {
    OfficialPlace.referee: AppointedOfficial(uid: 'r1', name: 'Kwame Addo'),
    OfficialPlace.assistant1: AppointedOfficial(uid: 'r2', name: 'Esi Baidoo'),
    OfficialPlace.assistant2: AppointedOfficial(uid: 'r3', name: 'Kojo Arthur'),
    OfficialPlace.fourth: AppointedOfficial(uid: 'r4', name: 'Yaw Mensah'),
    OfficialPlace.commissioner: _me,
  },
);

const _ground = HomeGround(
  pitch: PitchType.grass,
  medicalRoom: MedicalRoom.couch,
  vehicle: UsualVehicle.standby,
  medicName: 'Akosua Badu',
  medicRole: 'Nurse',
  medicPhone: '+233245550143',
);

TeamSheet _sheet(String team, String p) => TeamSheet(
  fixtureId: 'm1',
  teamId: team,
  category: Competition.division,
  starters: [for (var i = 1; i <= 11; i++) '$p$i'],
  bench: ['${p}12'],
  numbers: {for (var i = 1; i <= 12; i++) '$p$i': i},
  players: {
    for (var i = 1; i <= 12; i++)
      '$p$i': SheetPlayer(
        id: '$p$i',
        name: '$p player $i',
        position: 'CB',
        usual: i,
        code: 'GE26-01${i.toString().padLeft(2, '0')}',
      ),
  },
);

final _checks = MatchPlayerChecks(
  fixtureId: 'm1',
  results: {
    for (var i = 1; i <= 12; i++)
      'h$i': const PlayerCheck(result: CheckResult.match, teamId: 'ruf'),
    for (var i = 1; i <= 10; i++)
      'a$i': const PlayerCheck(result: CheckResult.match, teamId: 'ojo'),
    'a11': const PlayerCheck(result: CheckResult.absent, teamId: 'ojo'),
    'a12': const PlayerCheck(
      result: CheckResult.mismatch,
      teamId: 'ojo',
      note: 'Looks older',
    ),
  },
);

CommissionerForm _form(
  CommissionerReport report, {
  MatchOfficials officials = _all,
  String uid = 'c1',
  MatchReport? referee,
}) => CommissionerForm(
  fixture: _match(),
  report: report,
  officials: officials,
  writerUid: uid,
  refereeReport: referee,
);

/// Every question answered well, the vehicle there in time.
CommissionerReport _full() {
  final form = _form(const CommissionerReport());
  var r = const CommissionerReport()
      .answer(Ask.vehicleType, Answer.ambulance)
      .time(Ask.vehicleArrived, _at(14, 0))
      .withCrowd(350);
  for (final ask in ReportSection.values.expand(form.asks)) {
    if (ask.kind == AskKind.choice) {
      r = r.answer(ask, ask.options.first, uid: form.ratedUid(ask));
    }
  }
  return r
      .time(Ask.arrivedAt, _at(13, 25))
      .time(Ask.meetingAt, _at(14, 0))
      .time(Ask.kickOff, _at(15, 0))
      .time(Ask.halfTime, _at(15, 47))
      .time(Ask.secondHalf, _at(16, 2));
}

MatchReport _referee() => MatchReport(
  fixtureId: 'm1',
  homeId: 'ruf',
  awayId: 'ojo',
  squads: {
    'ruf': ReportSquad.fromSheet(_sheet('ruf', 'h')),
    'ojo': ReportSquad.fromSheet(_sheet('ojo', 'a')),
  },
  events: const [
    MatchEvent(
      id: 1,
      type: MatchEventType.goal,
      teamId: 'ruf',
      playerId: 'h9',
      minute: 10,
    ),
    MatchEvent(
      id: 2,
      type: MatchEventType.card,
      teamId: 'ojo',
      playerId: 'a4',
      minute: 20,
    ),
    MatchEvent(
      id: 3,
      type: MatchEventType.card,
      teamId: 'ojo',
      playerId: 'a4',
      minute: 70,
      card: CardColour.red,
    ),
    MatchEvent(
      id: 4,
      type: MatchEventType.sub,
      teamId: 'ojo',
      playerId: 'a5',
      onId: 'a12',
      minute: 60,
      reason: ReportReasons.headInjury,
    ),
  ],
  end: ReportEnd(
    times: {
      ReportTime.kickOff: _at(15, 4),
      ReportTime.halfTime: _at(15, 51),
      ReportTime.secondHalf: _at(16, 6),
      ReportTime.finalWhistle: _at(16, 56),
    },
  ),
);

final _out = Platform.environment['COMMISSIONER_OUT'];
final _frame = GlobalKey();

Future<void> _photo(WidgetTester tester, String name) async {
  if (_out == null) return;
  final box =
      _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

LeagueSettings _settings({bool on = true}) => LeagueSettings(
  commissionerSpells: {
    if (on) Competition.division: ReportSpell(from: DateTime(2027)),
  },
);

void main() {
  late SharedPreferences prefs;

  Future<void> pump(
    WidgetTester tester,
    Widget Function(DateTime now) screen, {
    double width = 375,
    double height = 720,
    Brightness brightness = Brightness.light,
    DateTime? now,
    MatchOfficials officials = _all,
    CommissionerReport? draft,
    HomeGround? ground = _ground,
    MatchPlayerChecks? checks,
    Fixture? fixture,
    bool on = true,
    bool sheetsFail = false,
    List<Fixture>? season,
    FakeReports? reports,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final at = now ?? _at(17, 30);
    final f = fixture ?? _match();
    SharedPreferences.setMockInitialValues({
      if (draft != null)
        CommissionerDraftNotifier.keyFor('c1', 'm1'): jsonEncode(draft.toMap()),
    });
    prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          isOnlineProvider.overrideWith((ref) => Stream.value(true)),
          liveLogRepositoryProvider.overrideWithValue(FakeLiveLogs()),
          matchReportRepositoryProvider.overrideWithValue(
            reports ?? FakeReports(),
          ),
          minuteProvider.overrideWithValue(at),
          appUserProvider.overrideWith(
            (ref) => Stream.value(
              const AppUser(
                uid: 'c1',
                role: UserRole.referee,
                displayName: 'Efua Quansah',
              ),
            ),
          ),
          leagueSettingsProvider.overrideWith(
            (ref) => Stream.value(_settings(on: on)),
          ),
          fixtureProvider.overrideWith((ref, id) => Stream.value(f)),
          seasonFixturesProvider.overrideWith(
            (ref) => Stream.value(season ?? [f]),
          ),
          matchOfficialsProvider.overrideWith(
            (ref, id) => Stream.value(officials),
          ),
          teamSheetProvider.overrideWith(
            (ref, key) => sheetsFail
                ? Stream.error(StateError('no'))
                : Stream.value(
                    key.$2 == 'ruf' ? _sheet('ruf', 'h') : _sheet('ojo', 'a'),
                  ),
          ),
          playerChecksProvider.overrideWith(
            (ref, id) => Stream.value(checks ?? _checks),
          ),
          homeGroundProvider.overrideWith((ref, id) => Stream.value(ground)),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: brightness == Brightness.dark
              ? AppTheme.dark()
              : AppTheme.light(),
          builder: (_, child) => RepaintBoundary(key: _frame, child: child),
          routerConfig: GoRouter(
            initialLocation: '/s',
            routes: [GoRoute(path: '/s', builder: (_, _) => screen(at))],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Widget report(DateTime now) =>
      CommissionerReportScreen(fixtureId: 'm1', now: now);

  CommissionerReport saved() => CommissionerReport.fromMap(
    jsonDecode(
      prefs.getString(CommissionerDraftNotifier.keyFor('c1', 'm1'))!,
    ),
  )!;

  Future<void> tapText(WidgetTester tester, String text, {int at = 0}) async {
    final target = find.text(text).at(at);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Finder box(Ask ask, String label) => find.descendant(
    of: find.byKey(ValueKey(ask)),
    matching: find.text(label),
  );

  // ---------- The form's logic ----------

  group('the sections', () {
    test('empty: only Player check is done, 31 answers to give', () {
      final f = _form(const CommissionerReport());
      expect(f.sectionsDone, 1);
      expect(f.totalLeft, 7 + 1 + 6 + 5 + 3 + 4 + 5);
      expect(f.firstUnfinished, ReportSection.arrival);
      expect(f.line(ReportSection.arrival), '7 questions');
      expect(f.line(ReportSection.protests), '1 question');
      expect(f.line(ReportSection.security), '3 questions'); // incidents: free
      expect(f.line(ReportSection.notes), 'Only if there is something');
    });

    test('everything answered', () {
      final f = _form(_full());
      expect(
        [for (final s in ReportSection.values) if (!f.isDone(s)) s],
        isEmpty,
      );
      expect(f.isComplete, isTrue);
      expect(f.sectionsDone, 8);
      expect(f.line(ReportSection.pitch), 'Done');
    });

    test('a bad answer needs a note in every section; late and fair do not', () {
      for (final ask in Ask.values.where((a) => a.kind == AskKind.choice)) {
        for (final a in ask.options) {
          final uid = _form(const CommissionerReport()).ratedUid(ask);
          final r = _full().answer(ask, a, uid: uid);
          if (ask == Ask.unusual || ask == Ask.vehicleType) continue;
          expect(_form(r).isAnswered(ask), !a.isBad, reason: '$ask $a');
          expect(
            _form(r.note(ask, 'It was so')).isAnswered(ask),
            isTrue,
            reason: '$ask $a with a note',
          );
        }
      }
      final r = _full().answer(Ask.nets, Answer.no).note(Ask.nets, 'One torn');
      expect(_form(r).line(ReportSection.pitch), 'Done · 1 problem');
      // Put right again: the note goes too
      expect(r.answer(Ask.nets, Answer.yes).notes, isEmpty);
      expect(r.answer(Ask.nets, null).answers[Ask.nets], isNull);
    });

    test('a vehicle that is there: which one, when, and if it left', () {
      final f = _full();
      bool done(CommissionerReport r) => _form(r).isAnswered(Ask.vehicle);
      expect(done(f), isTrue);
      expect(done(f.answer(Ask.vehicleType, null)), isFalse);
      expect(done(f.time(Ask.vehicleArrived, null)), isFalse);
      var r = f.withLeft(true);
      expect(done(r), isFalse);
      r = r
          .time(Ask.vehicleLeft, _at(15, 40))
          .note(Ask.vehicleWhy, 'Took 7 to hospital');
      expect(done(r), isFalse); // did it come back?
      expect(done(r.withNotBack(true)), isTrue);
      expect(done(r.time(Ask.vehicleBack, _at(16, 20))), isTrue);
      expect(done(r.time(Ask.vehicleBack, _at(15, 30))), isFalse);
    });

    test('the warm-up: half an hour before kick-off', () {
      bool late_(int h, int m) => _form(
        const CommissionerReport().time(Ask.vehicleArrived, _at(h, m)),
      ).isVehicleLate;
      expect(late_(14, 30), isFalse);
      expect(late_(14, 31), isTrue);
    });

    test('a late kick-off asks why; times in the wrong order are said', () {
      final r = _full().time(Ask.kickOff, _at(15, 4));
      final f = _form(r);
      expect(f.asks(ReportSection.match), contains(Ask.whyLate));
      expect(f.help(Ask.whyLate), '4 minutes after 3:00 pm');
      expect(f.left(ReportSection.match), 1);
      expect(_form(r.note(Ask.whyLate, 'No flags')).isComplete, isTrue);
      final wrong = _form(_full().time(Ask.secondHalf, _at(15, 40)));
      expect(wrong.timeProblem(Ask.secondHalf), 'This is before half-time');
      expect(wrong.isAnswered(Ask.secondHalf), isFalse);
    });

    test('an abandoned match may have no half-time', () {
      final r = _full()
          .time(Ask.halfTime, null)
          .time(Ask.secondHalf, null)
          .answer(Ask.unusual, Answer.abandoned)
          .note(Ask.unusual, 'Heavy rain');
      expect(_form(r).isDone(ReportSection.match), isTrue);
      expect(
        _form(r.answer(Ask.unusual, Answer.nothing)).left(ReportSection.match),
        2,
      );
    });

    test("the times come from the referee's report until one is set", () {
      final f = _form(const CommissionerReport(), referee: _referee());
      expect(f.time(Ask.halfTime), _at(15, 51));
      expect(f.help(Ask.halfTime), "From the referee's report");
      final mine = _form(
        const CommissionerReport().time(Ask.halfTime, _at(15, 50)),
        referee: _referee(),
      );
      expect(mine.time(Ask.halfTime), _at(15, 50));
      expect(mine.help(Ask.halfTime), isNull);
    });

    test('rated: every appointed official, never oneself or an absentee', () {
      List<Ask> asks(MatchOfficials o, [String uid = 'c1']) => _form(
        const CommissionerReport(),
        officials: o,
        uid: uid,
      ).asks(ReportSection.assessment);
      expect(asks(_all).length, 5);
      expect(asks(_all, 'r1'), isNot(contains(Ask.referee)));
      expect(
        asks(
          MatchOfficials(
            fixtureId: 'm1',
            places: _all.places,
            fourthAbsent: const {'by': 'c1'},
          ),
        ),
        isNot(contains(Ask.fourth)),
      );
      expect(asks(const MatchOfficials(fixtureId: 'm1')), [Ask.control]);
    });

    test('someone else is appointed: the old rating is not theirs', () {
      final r = _full()
          .answer(Ask.referee, Answer.poor, uid: 'r1')
          .note(Ask.referee, 'Came late');
      final other = _form(
        r,
        officials: _all.withPlace(
          OfficialPlace.referee,
          const AppointedOfficial(uid: 'r9', name: 'Ama Osei'),
        ),
      );
      expect(other.answer(Ask.referee), isNull);
      expect(other.note(Ask.referee), isNull);
      expect(other.isAnswered(Ask.referee), isFalse);
      // A bad rating of the new person doesn't take over the old note
      expect(r.answer(Ask.referee, Answer.poor, uid: 'r9').notes, isEmpty);
    });

    test('it opens 2 hours before kick-off, not for a postponed match', () {
      expect(CommissionerForm.isOpen(_match(), _at(12, 59)), isFalse);
      expect(CommissionerForm.isOpen(_match(), _at(13, 0)), isTrue);
      expect(
        CommissionerForm.isOpen(
          _match(status: FixtureStatus.postponed),
          _at(14, 0),
        ),
        isFalse,
      );
    });

    test('the draft comes back as it was; unknown words are left out', () {
      final r = _full()
          .answer(Ask.aed, Answer.notThere)
          .note(Ask.aed, 'The club has none')
          .withPlate('GR 1234-24')
          .withLeft(true)
          .withNotBack(true)
          .saved(_at(17, 0));
      final map = jsonDecode(jsonEncode(r.toMap())) as Map<String, dynamic>;
      expect(CommissionerReport.fromMap(map)!.toMap(), r.toMap());
      map['answers']['fromTheFuture'] = 'maybe';
      map['answers']['nets'] = 'maybe';
      final back = CommissionerReport.fromMap(map)!;
      expect(back.answers[Ask.nets], isNull);
      expect(back.answers[Ask.lines], Answer.yes);
      expect(CommissionerReport.fromMap('nonsense'), isNull);
    });
  });

  group('filled in by the app', () {
    CommissionerFacts facts({
      Fixture? f,
      MatchReport? referee,
      bool locked = true,
      bool failed = false,
    }) => CommissionerFacts(
      fixture: f ?? _match(),
      officials: _all,
      isLocked: locked,
      failed: failed,
      sheets: locked && !failed
          ? {'ruf': _sheet('ruf', 'h'), 'ojo': _sheet('ojo', 'a')}
          : const {},
      checks: _checks,
      refereeReport: referee,
    );
    Map<String, String> rows(CommissionerFacts f) => {
      for (final (_, list) in f.groups)
        for (final (a, b) in list) a: b,
    };

    test('the match, the officials and the sheets', () {
      final r = rows(facts());
      expect(r['Competition'], 'Division, Matchday 7');
      expect(r['Date'], 'Sat 9 Jan 2027');
      expect(r['Home'], 'Royal Unique FC, purple');
      expect(r['Assistants'], 'Esi Baidoo, Kojo Arthur');
      expect(r['Ojobi Rangers'], '11 and 1 reserve, 0 officials');
      expect(rows(facts(locked: false))['Ojobi Rangers'], 'Opens at 2:01 pm');
      // Never "No sheet saved" when it couldn't be read
      expect(rows(facts(failed: true))['Ojobi Rangers'], "Couldn't open it");
    });

    test('the result: nothing, the score, then all of it', () {
      expect(facts().result, isEmpty);
      expect(facts().waiting, contains('when Kwame Addo sends'));
      final sent = _match(result: const MatchResult(score: (home: 1, away: 0)));
      expect(facts(f: sent).result, [('Score', '1–0')]);
      expect(facts(f: sent).waiting, contains('approved'));
      final all = facts(f: sent, referee: _referee());
      expect(all.waiting, isNull);
      expect(all.result, [
        ('Score', '1–0 (half-time 1–0)'),
        ('Cards', 'OJO 4: yellow, then red'),
        ('Substitutions', 'RUF 0, OJO 0 and 1 concussion'),
      ]);
    });

    test('what Check players found', () {
      expect(facts().checkedText, "24 of 24 checked, 1 doesn't match");
      expect(
        facts().checkLine,
        "Filled in by itself · 1 doesn't match",
      );
      expect(facts().mismatches.single.$2.playerId, 'a12');
      expect(facts(failed: true).checkLine, contains("Couldn't open"));
    });

    test('Club says, or nothing at another ground', () {
      expect(clubSays(Ask.medic, _ground), 'Akosua Badu, nurse, 024 555 0143');
      expect(clubSays(Ask.vehicle, _ground), 'A standby vehicle');
      expect(clubSays(Ask.security, _ground), ''); // hasn't said
      expect(clubSays(Ask.aed, _ground), isNull); // never asked
      final here = _match();
      final park = _match(id: 'm2', venue: ' ojobi park');
      final away1 = _match(id: 'm3', venue: 'Apam Park');
      final away2 = _match(id: 'm4', venue: 'Apam Park');
      expect(isUsualGround(here, [here]), isTrue);
      expect(isUsualGround(here, [here, park, away1, away2]), isTrue);
      expect(isUsualGround(away1, [here, park, away1]), isFalse);
      expect(isUsualGround(here, [here, away1, away2]), isFalse);
    });
  });

  // ---------- The screen ----------

  testWidgets('a section: answer, note, saved on the phone, then the next', (
    tester,
  ) async {
    await pump(tester, report, now: _at(14, 10));
    expect(find.text('1 of 8 sections done'), findsOneWidget);
    expect(find.text('Due Sun 10 Jan, 5:00 pm'), findsOneWidget);
    expect(find.text('31 still to answer'), findsOneWidget);
    expect(find.text('Saved'), findsNothing);
    await tapText(tester, 'Pitch and equipment');
    expect(find.text('Section 5 of 9'), findsOneWidget);
    expect(find.text('Club says: Natural grass'), findsOneWidget);
    await tester.tap(box(Ask.pitch, 'Fair'));
    await tester.pumpAndSettle();
    expect(find.text('What happened?'), findsNothing); // fair needs no note
    expect(saved().answers[Ask.pitch], Answer.fair);
    expect(find.text('Saved'), findsOneWidget);
    for (final ask in [Ask.lines, Ask.nets, Ask.benches]) {
      await tester.tap(box(ask, 'Yes'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Back, 1 still to answer'), findsOneWidget);

    // No: the sheet to write in comes by itself
    await tester.tap(box(Ask.flags, 'No'));
    await tester.pumpAndSettle();
    expect(find.text('What happened?'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.enterText(find.byType(TextField), 'Two');
    await tester.pump();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Two were missing');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved().notes[Ask.flags], 'Two were missing');
    expect(saved().answers[Ask.flags], Answer.no);
    await tapText(tester, 'Next: Security and crowd');
    expect(find.text('Section 6 of 9'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey(Ask.crowd)),
        matching: find.byType(TextField),
      ),
      'about 350',
    );
    expect(saved().crowd, 350);
    await tester.binding.handlePopRoute(); // the phone's Back: the list
    await tester.pumpAndSettle();
    expect(find.text('Done · 1 problem'), findsOneWidget);
    expect(find.text('2 still to answer'), findsOneWidget);
  });

  testWidgets('closed without a note: it is asked for in red', (tester) async {
    await pump(tester, report);
    await tapText(tester, 'Protests');
    await tapText(tester, 'OJO');
    await tapText(tester, 'Cancel');
    expect(saved().answers[Ask.protest], Answer.away);
    expect(find.text('What happened? Needed'), findsOneWidget);
    expect(find.text('Back, 1 still to answer'), findsOneWidget);
  });

  testWidgets('medical: the red warning, the ambulance and its times', (
    tester,
  ) async {
    await pump(tester, report, height: 1700);
    await tapText(tester, 'Medical and safety');
    expect(find.text('Club says: A standby vehicle'), findsOneWidget);
    await tester.tap(box(Ask.medic, 'Not there'));
    await tester.pumpAndSettle();
    // Read first: no sheet jumps over it
    expect(
      find.text('GFA medical rules: the match should not start without this.'),
      findsOneWidget,
    );
    expect(find.text('What happened?'), findsNothing);
    await tester.tap(box(Ask.vehicle, 'Present'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Ambulance with crew');
    await tester.enterText(find.byType(TextField), 'gr 1234-24');
    expect(saved().plate, 'GR 1234-24');
    expect(find.textContaining('after the warm-up'), findsNothing);
    await tester.tap(find.text('Set time').first);
    await tester.pumpAndSettle();
    expect(
      find.text('It arrived. Kick-off was planned for 3:00 pm.'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(saved().times[Ask.vehicleArrived], _at(14, 0));
    await tapText(tester, 'It left during the match');
    expect(find.text('Why did it leave? Needed'), findsOneWidget);
    expect(find.text('Set time'), findsNWidgets(2));
    await tapText(tester, "It didn't come back");
    expect(find.text('Set time'), findsOneWidget);
  });

  testWidgets('late to the warm-up: the gold note', (tester) async {
    await pump(
      tester,
      report,
      height: 1700,
      draft: _full().time(Ask.vehicleArrived, _at(14, 38)),
    );
    await tapText(tester, 'Medical and safety');
    expect(find.textContaining('after the warm-up began'), findsOneWidget);
  });

  testWidgets("the club hasn't said; at another ground nothing is said", (
    tester,
  ) async {
    await pump(tester, report, height: 1500, ground: null);
    await tapText(tester, 'Medical and safety');
    expect(find.text("Club hasn't said"), findsNWidgets(3));
    final f = _match();
    await pump(
      tester,
      report,
      height: 1500,
      season: [
        f,
        _match(id: 'a', venue: 'Apam Park'),
        _match(id: 'b', venue: 'Apam Park'),
      ],
    );
    await tapText(tester, 'Medical and safety');
    expect(find.textContaining('Club'), findsNothing);
  });

  testWidgets('Player check and From the app fill in by themselves', (
    tester,
  ) async {
    await pump(tester, report, height: 1400);
    expect(find.text("Filled in by itself · 1 doesn't match"), findsOneWidget);
    await tapText(tester, 'Player check');
    expect(find.text('12 a player 12'), findsOneWidget);
    expect(find.text('OJO · GE26-0112'), findsOneWidget);
    expect(
      find.text("Face doesn't match the registered player"),
      findsOneWidget,
    );
    expect(find.byType(AnswerBoxes<Answer>), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapText(tester, 'From the app');
    expect(find.text('Nothing to fill in here'), findsOneWidget);
    expect(find.text('Royal Unique FC, purple'), findsOneWidget);
    expect(find.textContaining('when Kwame Addo sends'), findsOneWidget);
    await tapText(tester, 'Back');
    expect(find.text('1 of 8 sections done'), findsOneWidget);
  });

  testWidgets("a sheet that didn't open: said, with Try again", (tester) async {
    await pump(tester, report, height: 1400, sheetsFail: true);
    await tapText(tester, 'Player check');
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('No sheet saved'), findsNothing);
  });

  testWidgets('who may open it, when, and where it is asked for', (
    tester,
  ) async {
    await pump(tester, report, now: _at(12, 30));
    expect(
      find.text(
        'It opens 2 hours before kick-off, Sat 9 Jan at 1:00 pm.',
      ),
      findsOneWidget,
    );
    await pump(tester, report, on: false);
    expect(find.text('Not asked for'), findsOneWidget);
    await pump(
      tester,
      report,
      officials: _all.withPlace(OfficialPlace.referee, _me),
    );
    expect(find.text('Only the commissioner'), findsOneWidget);
  });

  testWidgets('everything answered: back to the match', (tester) async {
    await pump(tester, report, draft: _full(), height: 1100);
    expect(find.text('8 of 8 sections done'), findsOneWidget);
    expect(find.textContaining('coming soon'), findsOneWidget);
    expect(find.text('Back to the match'), findsOneWidget);
  });

  // ---------- "You are the commissioner" ----------

  group('one card, three jobs', () {
    Widget card(DateTime now) => Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: CommissionerCard(fixture: _match(), now: now, isFa: false),
      ),
    );
    const none = MatchPlayerChecks(fixtureId: 'm1');
    Finder button(String text) => find.widgetWithText(FilledButton, text);

    testWidgets('the day before, 2 hours before, at the lock, after it', (
      tester,
    ) async {
      await pump(tester, card, now: _at(9, 0), checks: none);
      expect(find.byType(FilledButton), findsNothing);
      expect(
        find.text('Opens at 2:01 pm, when the sheets lock'),
        findsOneWidget,
      );
      expect(
        find.text('Opens 2 hours before kick-off, 1:00 pm'),
        findsOneWidget,
      );
      await pump(tester, card, now: _at(13, 10), checks: none);
      expect(button('Write the report'), findsOneWidget);
      await pump(tester, card, now: _at(14, 10), checks: none);
      expect(button('Check players'), findsOneWidget);
      expect(
        find.text('Open now, until 5:00 pm. 0 of 24 checked'),
        findsOneWidget,
      );
      expect(
        find.text('Yaw Mensah, 4th official, keeps it'),
        findsOneWidget,
      );
      expect(find.text('Not here?'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      await _photo(tester, 'card-lock');
      await pump(tester, card, draft: const CommissionerReport());
      expect(find.text("24 of 24 checked, 1 doesn't match"), findsOneWidget);
      expect(find.text('1 of 8 sections done'), findsOneWidget);
      expect(button('Continue the report'), findsOneWidget);
      await _photo(tester, 'card-after');
    });

    testWidgets('with no 4th official the log comes first', (tester) async {
      final alone = _all.withPlace(OfficialPlace.fourth, null);
      await pump(
        tester,
        card,
        now: _at(15, 10),
        checks: none,
        officials: alone,
        width: 320,
        brightness: Brightness.dark,
      );
      expect(button('Open the live log'), findsOneWidget);
      expect(find.text('Check'), findsOneWidget);
      expect(find.textContaining('There is no 4th official'), findsOneWidget);
      await _photo(tester, 'card-log-320-dark');
    });

    testWidgets('not switched on: two jobs; not mine: nothing', (tester) async {
      await pump(tester, card, on: false);
      expect(find.text('Players check'), findsOneWidget);
      expect(find.text('Your report'), findsNothing);
      await pump(
        tester,
        card,
        officials: _all.withPlace(OfficialPlace.commissioner, null),
      );
      expect(find.text('You are the commissioner'), findsNothing);
    });
  });

  // ---------- The look ----------

  for (final b in Brightness.values) {
    for (final width in [320.0, 375.0, 1280.0]) {
      testWidgets('every section, $width wide, ${b.name}', (tester) async {
        final draft = _full()
            .answer(Ask.awayMeeting, Answer.late)
            .time(Ask.vehicleArrived, _at(14, 38))
            .withPlate('GR 1234-24')
            .withLeft(true)
            .time(Ask.vehicleLeft, _at(15, 40))
            .note(Ask.vehicleWhy, 'Took 7 F. Lamptey (RUF) to Apam hospital.')
            .answer(Ask.medic, Answer.notThere)
            .time(Ask.kickOff, _at(15, 4))
            .answer(Ask.protest, Answer.away)
            .note(Ask.protest, 'They say 9 for RUF is suspended.');
        await pump(
          tester,
          report,
          width: width,
          height: 900,
          brightness: b,
          draft: draft,
        );
        final name = '${width.toInt()}-${b.name}';
        await _photo(tester, 'list-$name');
        for (final s in ReportSection.values) {
          // The laptop's right side also has the title: the list is first
          await tapText(tester, s.title);
          await _photo(tester, '${s.name}-$name');
          if (width < 840) {
            await tester.tap(find.byType(BackButton));
            await tester.pumpAndSettle();
          }
        }
        await tapText(tester, 'From the app');
        await _photo(tester, 'app-$name');
      });
    }
  }
}
