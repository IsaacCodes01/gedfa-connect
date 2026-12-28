import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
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
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_facts.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/commissioner_report_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/live_log_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/match_report_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/fa_report_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/read_only_screens.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/commissioner_card.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/fa_commissioner_report.dart';
import 'package:gedfa_connect/features/notifications/data/reminder_repository.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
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

import 'fake_commissioner_reports.dart';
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

class _Reminders implements ReminderRepository {
  final sent = <String>[];
  final _changes = StreamController<Map<String, DateTime>>.broadcast();

  @override
  Future<void> remindReport(ReportDuty duty) async {
    final key = ReminderRepository.reportKey(duty.fixture.id, duty.person.uid);
    sent.add('${ReminderRepository.reportKind(duty).name} $key');
    _changes.add({key: DateTime(2027, 1, 10, 19)});
  }

  @override
  Future<void> remindSheet(Fixture f, FixtureSide side) async {}

  @override
  Stream<Map<String, DateTime>> watchToday(NotificationKind kind) async* {
    yield const {};
    yield* _changes.stream;
  }
}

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
    String draftOf = 'c1',
    HomeGround? ground = _ground,
    MatchPlayerChecks? checks,
    Fixture? fixture,
    bool on = true,
    bool sheetsFail = false,
    List<Fixture>? season,
    FakeReports? reports,
    FakeCommissionerReports? mine,
    FakeLiveLogs? logs,
    _Reminders? reminders,
    String? phone,
    AppUser user = const AppUser(
      uid: 'c1',
      role: UserRole.referee,
      displayName: 'Efua Quansah',
    ),
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final at = now ?? _at(17, 30);
    final f = fixture ?? _match();
    SharedPreferences.setMockInitialValues({
      if (draft != null)
        CommissionerDraftNotifier.keyFor(draftOf, 'm1'): jsonEncode(
          draft.toMap(),
        ),
    });
    prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
          sharedPreferencesProvider.overrideWithValue(prefs),
          isOnlineProvider.overrideWith((ref) => Stream.value(true)),
          liveLogRepositoryProvider.overrideWithValue(logs ?? FakeLiveLogs()),
          matchReportRepositoryProvider.overrideWithValue(
            reports ?? FakeReports(),
          ),
          commissionerReportRepositoryProvider.overrideWithValue(
            mine ?? FakeCommissionerReports(),
          ),
          minuteProvider.overrideWithValue(at),
          reminderRepositoryProvider.overrideWithValue(
            reminders ?? _Reminders(),
          ),
          personPhoneProvider.overrideWith((ref, uid) => Stream.value(phone)),
          appUserProvider.overrideWith((ref) => Stream.value(user)),
          currentUserProvider.overrideWith((ref) => Stream.value(null)),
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
    jsonDecode(prefs.getString(CommissionerDraftNotifier.keyFor('c1', 'm1'))!),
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
      expect([
        for (final s in ReportSection.values)
          if (!f.isDone(s)) s,
      ], isEmpty);
      expect(f.isComplete, isTrue);
      expect(f.sectionsDone, 8);
      expect(f.line(ReportSection.pitch), 'Done');
    });

    test(
      'a bad answer needs a note in every section; late and fair do not',
      () {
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
        final r = _full()
            .answer(Ask.nets, Answer.no)
            .note(Ask.nets, 'One torn');
        expect(_form(r).line(ReportSection.pitch), 'Done · 1 problem');
        // Put right again: the note goes too
        expect(r.answer(Ask.nets, Answer.yes).notes, isEmpty);
        expect(r.answer(Ask.nets, null).answers[Ask.nets], isNull);
      },
    );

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
      expect(facts(f: sent).waiting, contains('Getting the cards'));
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
      expect(facts().checkLine, "Filled in by itself · 1 doesn't match");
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
      // The club's own ground (4d4), whatever the season says
      expect(isOwnGround(here, 'Ojobi  park ', [away1, away2]), isTrue);
      expect(isOwnGround(here, 'Apam Park', [here, park]), isFalse);
      expect(isOwnGround(here, '', [here, away1, away2]), isFalse);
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
      find.text('It opens 2 hours before kick-off, Sat 9 Jan at 1:00 pm.'),
      findsOneWidget,
    );
    await pump(tester, report, on: false);
    expect(find.text('Not asked for'), findsOneWidget);
    await pump(
      tester,
      report,
      officials: _all.withPlace(OfficialPlace.fourth, _me),
    );
    expect(find.text('Only the commissioner'), findsOneWidget);
  });

  // ---------- The FA reads it (4d5) ----------

  group('the FA', () {
    const fa = AppUser(uid: 'fa1', role: UserRole.faAdmin, displayName: 'Ama');
    final played = _match(result: const MatchResult(score: (home: 1, away: 0)));
    // As in the mockup: OJO late, a poor pitch, the ambulance away for a bit
    CommissionerReport story() => _form(
      _full()
          .answer(Ask.awayMeeting, Answer.late)
          .answer(Ask.pitch, Answer.poor)
          .note(Ask.pitch, 'A hole in front of the east goal')
          .withPlate('GR 1234-24')
          .time(Ask.vehicleArrived, _at(14, 38))
          .withLeft(true)
          .time(Ask.vehicleLeft, _at(15, 40))
          .time(Ask.vehicleBack, _at(16, 20))
          .note(Ask.vehicleWhy, 'took a player to Winneba'),
    ).whole;
    SentCommissionerReport sent({
      String writer = 'c1',
      CommissionerStatus status = CommissionerStatus.submitted,
    }) => SentCommissionerReport(
      report: story(),
      status: status,
      writerName: 'Efua Quansah',
      writerId: writer,
      signedAt: _at(17, 32),
      sentAt: _at(17, 32),
      returnReason: status == CommissionerStatus.returned
          ? 'Which goal?'
          : null,
      readByName: status == CommissionerStatus.read ? 'Ama Owusu' : null,
      readAt: status == CommissionerStatus.read
          ? DateTime(2027, 1, 10, 8, 10)
          : null,
    );
    FakeReports referee([ReportStatus status = ReportStatus.submitted]) =>
        FakeReports(
          SentReport(
            report: _referee(),
            status: status,
            refereeName: 'Kwame Addo',
            signedAt: _at(17, 20),
            sentAt: _at(17, 20),
          ),
        );

    test('what comes first, and the rest of each section', () {
      final form = sent().form(played);
      expect(
        [for (final l in form.lookFirst) (l.title, l.value)],
        [
          ('Ojobi Rangers at the meeting', 'Late'),
          ('Ambulance or standby vehicle', 'Present'),
          ('Condition of the pitch', 'Poor'),
        ],
      );
      expect(
        form.lookFirst[1].note.map((n) => n.$1).join(),
        'Ambulance with crew, GR 1234-24. Arrived 2:38 pm, after the warm-up '
        'began. Left 3:40 pm, back 4:20 pm: took a player to Winneba',
      );
      expect(
        [
          for (final (text, warn) in form.lookFirst[1].note)
            if (warn) text,
        ],
        ['after the warm-up began'],
      );
      // Every question once: above, or in its section
      final all = [
        ...form.lookFirst,
        for (final s in ReportSection.values) ...form.rest(s),
      ];
      expect(all, hasLength(ReportSection.values.expand(form.asks).length));
      expect(form.rest(ReportSection.protests).single.value, 'None');
      expect(
        form.rest(ReportSection.arrival).first.title,
        'The commissioner arrived',
      );
      expect(form.rest(ReportSection.assessment).first.help, 'Referee');
    });

    test('poor: only what is bad, not what is late or fair', () {
      expect(sent().form(played).poor, ['Condition of the pitch: Poor']);
      expect(_form(_full()).poor, isEmpty);
      final r = _full()
          .answer(Ask.protest, Answer.away)
          .answer(Ask.lines, Answer.no)
          .answer(Ask.spectators, Answer.fair);
      expect(_form(r).poor, [
        'Any protest before the match: OJO',
        'Lines marked: No',
      ]);
    });

    test('the players check, club by club', () {
      final facts = CommissionerFacts(
        fixture: played,
        sheets: {'ruf': _sheet('ruf', 'h'), 'ojo': _sheet('ojo', 'a')},
        isLocked: true,
        checks: _checks,
      );
      final home = facts.checkRead(played.home);
      expect((home.value, home.tone), ('12 match', AnswerTone.good));
      final away = facts.checkRead(played.away);
      expect(
        (away.value, away.tone),
        ("10 match, 1 doesn't, 1 absent", AnswerTone.bad),
      );
      expect(
        away.note.single.$1,
        "12 a player 12: face doesn't match the registered player "
        '("Looks older").',
      );
      final none = CommissionerFacts(fixture: played, isLocked: true);
      expect(none.checkRead(played.home).value, 'No sheet saved');
    });

    Future<FakeCommissionerReports> open(
      WidgetTester tester, {
      SentCommissionerReport? report,
      FakeReports? reports,
      double width = 375,
      double height = 720,
      Brightness brightness = Brightness.light,
      bool commissioner = true,
      bool on = true,
      Fixture? fixture,
      DateTime? now,
      _Reminders? reminders,
      String? phone,
      MatchOfficials officials = _all,
    }) async {
      final desk = FakeCommissionerReports(report);
      await pump(
        tester,
        (_) => FaReportScreen(fixtureId: 'm1', commissioner: commissioner),
        user: fa,
        fixture: fixture ?? played,
        reports: reports ?? referee(),
        mine: desk,
        width: width,
        height: height,
        brightness: brightness,
        on: on,
        now: now,
        reminders: reminders,
        phone: phone,
        officials: officials,
      );
      return desk;
    }

    testWidgets('two tabs; Mark as read, and it is closed', (tester) async {
      final desk = await open(tester, report: sent(), commissioner: false);
      expect(find.text('Review the reports'), findsOneWidget);
      expect(find.text('Approve the report'), findsOneWidget);
      await _photo(tester, 'fa-tab-referee');
      await tapText(tester, 'Commissioner');
      expect(find.text('Approve the report'), findsNothing);
      expect(find.text('Look at these first'), findsOneWidget);
      expect(find.text('All of it is above'), findsNothing);
      await _photo(tester, 'fa-tab-commissioner');
      await tapText(tester, 'Mark as read');
      expect(desk.asked, ['read']);
      expect(find.text('Mark as read'), findsNothing);
      expect(find.text('Send it back to correct'), findsNothing);
      expect(
        find.textContaining('Read by Ama, Sun 10 Jan', findRichText: true),
        findsOneWidget,
      );
      await _photo(tester, 'fa-read');
    });

    testWidgets('sent back with a reason', (tester) async {
      final desk = await open(tester, report: sent());
      await tapText(tester, 'Send it back to correct');
      expect(find.text('To Efua Quansah, commissioner'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Which goal?');
      await tester.pumpAndSettle();
      await tapText(tester, 'Send back');
      expect(desk.asked, ['back: Which goal?']);
      expect(
        find.textContaining(
          'Sent back to Efua Quansah. It comes back',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('Mark as read'), findsNothing);
    });

    testWidgets("one's own: another FA official reads it", (tester) async {
      await open(tester, report: sent(writer: 'fa1'));
      expect(
        find.textContaining(
          'by you, Efua Quansah. Written by an FA official.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('another FA official marks', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Mark as read'), findsNothing);
      expect(find.text('Send it back to correct'), findsNothing);
      await _photo(tester, 'fa-own');
    });

    testWidgets("GEDFA doesn't take it: said, and the button stays", (
      tester,
    ) async {
      final desk = await open(tester, report: sent());
      desk.refuse = true;
      await tapText(tester, 'Mark as read');
      expect(find.text('Mark as read'), findsOneWidget);
      expect(desk.asked, isEmpty);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('nothing sent yet; the referee sends nothing either', (
      tester,
    ) async {
      await open(tester, reports: FakeReports(), fixture: _match());
      expect(find.text('Waiting for the report'), findsOneWidget);
      expect(
        find.text('Efua Quansah, commissioner, has until Sun 10 Jan, 5:00 pm.'),
        findsOneWidget,
      );
      await tapText(tester, 'Referee');
      expect(find.text("The referee hasn't sent it yet."), findsOneWidget);
    });

    // ---------- Late (4d6) ----------
    final next = DateTime(2027, 1, 10, 19);

    testWidgets('late: Call and Remind, once in 10 minutes', (tester) async {
      final reminders = _Reminders();
      await open(tester, now: next, reminders: reminders, phone: '0244123456');
      expect(
        find.textContaining('The report is late, 2 h', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Efua Quansah, commissioner. It was due Sun 10 Jan, 5:00 pm.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('Waiting for the report'), findsNothing);
      expect(find.text('Call the commissioner'), findsOneWidget);
      expect(find.bySemanticsLabel('Commissioner, late'), findsOneWidget);
      await _photo(tester, 'fa-late');
      await tapText(tester, 'Remind');
      expect(reminders.sent, ['commissionerReminder m1 person:c1']);
      expect(find.text('Reminded'), findsOneWidget);
      await tester.tap(find.text('Reminded'));
      await tester.pumpAndSettle();
      expect(reminders.sent, hasLength(1));
      await _photo(tester, 'fa-late-reminded');
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('late, no number; and small and dark', (tester) async {
      await open(
        tester,
        now: next,
        width: 320,
        height: 568,
        brightness: Brightness.dark,
      );
      expect(find.text('Call the commissioner'), findsNothing);
      expect(
        find.textContaining('No phone number yet. Efua Quansah'),
        findsOneWidget,
      );
      expect(find.text('Remind'), findsOneWidget);
      await _photo(tester, 'fa-late-dark');
    });

    testWidgets("late, one's own: nobody reminds themselves", (tester) async {
      await open(
        tester,
        now: next,
        phone: '0244123456',
        officials: const MatchOfficials(
          fixtureId: 'm1',
          places: {
            OfficialPlace.commissioner: AppointedOfficial(
              uid: 'fa1',
              name: 'Ama',
            ),
          },
        ),
      );
      expect(
        find.textContaining('You are the commissioner.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Call the commissioner'), findsNothing);
      expect(find.text('Remind'), findsNothing);
    });

    testWidgets('it came late: said, and no longer red', (tester) async {
      final came = sent();
      await open(
        tester,
        now: next,
        report: SentCommissionerReport(
          report: came.report,
          status: came.status,
          writerName: came.writerName,
          writerId: came.writerId,
          signedAt: DateTime(2027, 1, 10, 18, 30),
          sentAt: DateTime(2027, 1, 10, 18, 30),
        ),
      );
      expect(
        find.textContaining(
          'Sent late. Signed Sun 10 Jan, 6:30 pm',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Commissioner, late'), findsNothing);
    });

    testWidgets('late on Match details', (tester) async {
      await pump(
        tester,
        (now) => Scaffold(
          body: SingleChildScrollView(
            child: FaCommissionerCard(fixture: played, now: now),
          ),
        ),
        user: fa,
        fixture: played,
        now: next,
        phone: '0244123456',
      );
      expect(find.text('Call the commissioner'), findsOneWidget);
      expect(find.text('Remind'), findsOneWidget);
      expect(find.textContaining('has until'), findsNothing);
      await _photo(tester, 'fa-card-late');
    });

    testWidgets('not switched on: one page as before', (tester) async {
      await open(tester, on: false);
      expect(find.text('Review the report'), findsOneWidget);
      expect(find.text('Commissioner'), findsNothing);
      expect(find.text('Approve the report'), findsOneWidget);
    });

    testWidgets('approved, then on to the one that waits', (tester) async {
      final desk = referee();
      await open(tester, report: sent(), reports: desk, commissioner: false);
      await tapText(tester, 'Approve the report');
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(desk.asked, ['approve']);
      expect(find.text('Mark as read'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(tester.takeException(), isNull);
    });

    for (final (width, height, b) in const [
      (320.0, 568.0, Brightness.dark),
      (375.0, 3600.0, Brightness.light),
      (700.0, 1000.0, Brightness.light),
      (1280.0, 760.0, Brightness.light),
      (1280.0, 3400.0, Brightness.dark),
    ]) {
      testWidgets('it fits, $width x $height', (tester) async {
        await open(
          tester,
          report: sent(),
          width: width,
          height: height,
          brightness: b,
        );
        expect(find.text('Mark as read'), findsOneWidget);
        // Side by side on a laptop: no tabs
        final wide = width > 1000;
        expect(find.text('Commissioner'), findsNWidgets(wide ? 0 : 1));
        expect(
          find.text('Approve the report'),
          wide ? findsOneWidget : findsNothing,
        );
        await _photo(tester, 'fa-${width.toInt()}x${height.toInt()}');
      });
    }

    testWidgets('Match details: the card for every state', (tester) async {
      for (final (report, words) in [
        (null, 'Efua Quansah has until Sun 10 Jan, 5:00 pm.'),
        (
          sent(),
          'Signed Sat 9 Jan, 5:32 pm by Efua Quansah. Nobody has read it yet.',
        ),
        (
          sent(writer: 'fa1'),
          'Signed Sat 9 Jan, 5:32 pm by you. Another FA official marks it as '
              'read.',
        ),
        (
          sent(status: CommissionerStatus.returned),
          'Sent back to Efua Quansah: "Which goal?"',
        ),
        (
          sent(status: CommissionerStatus.read),
          'Read by Ama Owusu, Sun 10 Jan, 8:10 am',
        ),
      ]) {
        await pump(
          tester,
          (now) => Scaffold(
            body: FaCommissionerCard(fixture: played, now: now),
          ),
          user: fa,
          fixture: played,
          mine: FakeCommissionerReports(report),
        );
        expect(find.text(words), findsOneWidget);
        expect(
          find.text("Read the commissioner's report"),
          report == null ? findsNothing : findsOneWidget,
        );
      }
      await pump(
        tester,
        (now) => Scaffold(
          body: FaCommissionerCard(fixture: played, now: now),
        ),
        user: fa,
        fixture: played,
        on: false,
      );
      expect(find.text("The commissioner's report"), findsNothing);
    });

    testWidgets("the lists leave out one's own; the writer hears it is back", (
      tester,
    ) async {
      Future<(int, List<String>)> of(
        AppUser user,
        SentCommissionerReport report,
      ) async {
        late WidgetRef seen;
        await pump(
          tester,
          (_) => Consumer(
            builder: (_, ref, _) {
              seen = ref;
              ref
                ..watch(reportsToReadProvider)
                ..watch(reportBellProvider);
              return const SizedBox();
            },
          ),
          user: user,
          fixture: played,
          mine: FakeCommissionerReports(report),
        );
        return (
          seen.read(reportsToReadProvider).value!.length,
          [
            for (final n in seen.read(reportBellProvider))
              if (n.id.startsWith('commissionerReturned')) n.body,
          ],
        );
      }

      const me = AppUser(uid: 'c1', role: UserRole.referee);
      final (count, none) = await of(fa, sent());
      expect(count, 1);
      expect(none, isEmpty);
      expect((await of(fa, sent(writer: 'fa1'))).$1, 0);
      expect((await of(me, sent())).$1, 0);
      final (_, notes) = await of(
        me,
        sent(status: CommissionerStatus.returned),
      );
      expect(notes, [
        'Your commissioner\'s report: "Which goal?" Correct it, then sign it '
            'again.',
      ]);
    });
  });

  // ---------- Sign and send (4d4) ----------

  group('sign and send', () {
    final sentMatch = _match(
      result: const MatchResult(score: (home: 1, away: 0)),
    );
    FilledButton button(WidgetTester t, String text) =>
        t.widget<FilledButton>(find.widgetWithText(FilledButton, text));
    String? stored() =>
        prefs.getString(CommissionerDraftNotifier.keyFor('c1', 'm1'));
    Future<void> sign(WidgetTester tester) async {
      await tapText(tester, 'Read and sign');
      expect(button(tester, 'Sign at the bottom first').onPressed, isNull);
      await tapText(tester, 'Tap here to sign');
      await tapText(tester, 'Send to GEDFA');
    }

    SentCommissionerReport there(CommissionerStatus status, {String? why}) =>
        SentCommissionerReport(
          report: _form(_full()).whole,
          status: status,
          writerName: 'Efua Quansah',
          signedAt: _at(17, 32),
          sentAt: _at(17, 32),
          returnReason: why,
          returnedAt: why == null ? null : _at(19, 0),
          readAt: status == CommissionerStatus.read ? _at(20, 10) : null,
          readByName: 'Ama Owusu',
        );

    test('when it can be sent', () {
      bool can(DateTime now, {CommissionerReport? r, Fixture? f}) =>
          CommissionerForm(
            fixture: f ?? _match(),
            report: r ?? _full(),
          ).canSend(now);
      expect(can(_at(16, 44)), isFalse);
      expect(can(_at(16, 45)), isTrue); // 2 x 45 and the break
      expect(can(_at(15, 30), f: sentMatch), isTrue);
      final stopped = _full().answer(Ask.unusual, Answer.abandoned);
      expect(can(_at(15, 30), r: stopped), isTrue);
      expect(can(_at(14, 50), r: stopped), isFalse);
      expect(
        can(_at(18, 0), f: _match(status: FixtureStatus.postponed)),
        isFalse,
      );
    });

    test('what is signed: only what is asked, with the names and times', () {
      final r = _full()
          .answer(Ask.fourth, Answer.poor, uid: 'someone-before')
          .answer(Ask.vehicle, Answer.notThere)
          .note(Ask.vehicle, 'Never came')
          .withPlate('GR 1234-24')
          .withLeft(true)
          .time(Ask.halfTime, null);
      final w = _form(r, referee: _referee()).whole;
      expect(w.answers.containsKey(Ask.fourth), isFalse); // not theirs
      expect(w.answers.containsKey(Ask.vehicleType), isFalse);
      expect((w.plate, w.left), ('', false));
      expect(w.times[Ask.vehicleArrived], isNull);
      expect(w.times[Ask.halfTime], _at(15, 51)); // the referee's
      expect(w.rated[Ask.referee], 'r1');
      expect(w.names[Ask.referee], 'Kwame Addo');
      expect(w.names.keys.toSet(), w.rated.keys.toSet());
      // The page is drawn from what was signed, whoever is appointed later
      final page = CommissionerForm.signed(_match(), w);
      expect(page.lines(ReportSection.assessment).first, (
        title: 'Kwame Addo, Referee',
        value: 'Very good',
        note: null,
        bad: false,
      ));
      expect(page.lines(ReportSection.assessment).length, 4);
    });

    test('the largest report fits what the rules allow', () {
      final all = _form(
        _full()
            .withLeft(true)
            .time(Ask.vehicleLeft, _at(15, 40))
            .note(Ask.vehicleWhy, 'Hospital')
            .time(Ask.vehicleBack, _at(16, 10)),
      ).whole;
      expect(all.answers.length, 26);
      expect(all.times.length, 8);
    });

    test('GEDFA keeps real times and nothing of the phone; it comes back', () {
      final w = _form(
        _full(),
      ).whole.saved(_at(17, 0)).signed(_at(17, 32), 'Efua Quansah');
      final body = commissionerBody(w);
      expect(body['times']['kickOff'], Timestamp.fromDate(_at(15, 0)));
      for (final key in ['savedAt', 'signedAt', 'signedBy']) {
        expect(body.containsKey(key), isFalse);
      }
      final back = sentCommissionerFrom({
        ...body,
        'status': 'submitted',
        'writerName': 'Efua Quansah',
        'signedAt': Timestamp.fromDate(_at(17, 32)),
      })!;
      expect(back.report.toMap(), (_form(_full()).whole).toMap());
      expect(back.signedAt, _at(17, 32));
      expect(back.sentAt, isNull);
    });

    testWidgets('read, sign, send; the phone keeps nothing; see it again', (
      tester,
    ) async {
      final mine = FakeCommissionerReports();
      await pump(
        tester,
        report,
        draft: _full().answer(Ask.nets, Answer.no).note(Ask.nets, 'One torn'),
        fixture: sentMatch,
        mine: mine,
      );
      expect(find.text('8 of 8 sections done'), findsOneWidget);
      await tapText(tester, 'Read and sign');
      expect(find.text('One torn'), findsOneWidget);
      expect(find.text('OJO 12 a player 12'), findsOneWidget);
      // Leaving the page takes the signature back
      await tapText(tester, 'Tap here to sign');
      expect(button(tester, 'Send to GEDFA').onPressed, isNotNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('8 of 8 sections done'), findsOneWidget);
      await sign(tester);
      expect(mine.sent.single.names[Ask.referee], 'Kwame Addo');
      expect(stored(), isNull);
      expect(find.text('Sent to GEDFA'), findsOneWidget);
      expect(find.text('Sat 9 Jan, 5:30 pm'), findsNWidgets(2));
      await tapText(tester, 'See my report');
      expect(find.text('Tap here to sign'), findsNothing);
      expect(find.text('One torn'), findsOneWidget);
      await tapText(tester, 'Back');
      expect(find.text('Sent to GEDFA'), findsOneWidget);
    });

    testWidgets('no signal: it waits, then goes by itself', (tester) async {
      final mine = FakeCommissionerReports()..noSignal = true;
      await pump(tester, report, draft: _full(), mine: mine);
      await sign(tester);
      expect(find.text('Signed. Waiting for signal'), findsOneWidget);
      expect(
        find.text(
          'It counts as in time: you signed before Sun 10 Jan, 5:00 pm',
        ),
        findsOneWidget,
      );
      expect(stored(), isNotNull);
      mine.signalBack();
      await tester.pumpAndSettle();
      expect(find.text('Sent to GEDFA'), findsOneWidget);
      expect(stored(), isNull);
    });

    testWidgets('refused: nothing is lost, open it or try again', (
      tester,
    ) async {
      final mine = FakeCommissionerReports()..refuse = true;
      await pump(tester, report, draft: _full(), mine: mine);
      await sign(tester);
      expect(find.text("GEDFA didn't take it"), findsOneWidget);
      mine.refuse = false;
      await tapText(tester, 'Open it');
      expect(find.text('8 of 8 sections done'), findsOneWidget);
      expect(saved().signedAt, isNull);
      await sign(tester);
      expect(find.text('Sent to GEDFA'), findsOneWidget);
    });

    testWidgets('sent back: the reason, from what GEDFA has, then again', (
      tester,
    ) async {
      final mine = FakeCommissionerReports(
        there(CommissionerStatus.returned, why: 'Was the hole filled?'),
      );
      await pump(tester, report, now: _at(19, 30), mine: mine);
      expect(find.textContaining('Was the hole filled?'), findsOneWidget);
      expect(find.text('8 of 8 sections done'), findsOneWidget);
      await sign(tester);
      expect(mine.sent.length, 1);
      expect(find.text('Sent to GEDFA'), findsOneWidget);
    });

    testWidgets('read by the FA', (tester) async {
      final mine = FakeCommissionerReports(there(CommissionerStatus.read));
      await pump(tester, report, mine: mine);
      expect(find.text('The FA has read it'), findsOneWidget);
      expect(find.text('Ama Owusu, Sat 9 Jan, 8:10 pm'), findsOneWidget);
    });

    testWidgets('during the match it waits', (tester) async {
      await pump(tester, report, draft: _full(), now: _at(16, 30));
      expect(button(tester, 'Send it after the match').onPressed, isNull);
    });
  });

  // ---------- Only to read (4d4) ----------

  group('only to read', () {
    final sentMatch = _match(
      result: const MatchResult(score: (home: 1, away: 0)),
    );
    FakeReports referee() => FakeReports(
      SentReport(
        report: _referee(),
        status: ReportStatus.submitted,
        refereeName: 'Kwame Addo',
        signedAt: _at(17, 20),
        sentAt: _at(17, 20),
      ),
      {'notes': 'For the FA only'},
    );
    Widget theirs(DateTime now) =>
        RefereeReportScreen(fixtureId: 'm1', now: now);
    Widget log(DateTime now) => ClosedLogScreen(fixtureId: 'm1', now: now);

    testWidgets("the referee's report, without its notes; or not sent yet", (
      tester,
    ) async {
      await pump(
        tester,
        theirs,
        fixture: sentMatch,
        reports: referee(),
        height: 1000,
      );
      expect(find.text('Read only'), findsOneWidget);
      expect(
        find.text('You can read it, not change it. The FA is checking it.'),
        findsOneWidget,
      );
      expect(
        find.text('Signed Sat 9 Jan, 5:20 pm by Kwame Addo.'),
        findsOneWidget,
      );
      expect(find.textContaining('For the FA only'), findsNothing);
      await _photo(tester, 'referee-report');
      await pump(tester, theirs);
      expect(find.text('Not sent yet'), findsOneWidget);
      expect(
        find.textContaining('Kwame Addo has until Sun 10 Jan, 5:00 pm.'),
        findsOneWidget,
      );
      await pump(
        tester,
        theirs,
        officials: _all.withPlace(OfficialPlace.commissioner, null),
      );
      expect(find.text('Only the commissioner'), findsOneWidget);
    });

    testWidgets("its times and cards come into the form at once", (
      tester,
    ) async {
      await pump(
        tester,
        report,
        fixture: sentMatch,
        reports: referee(),
        height: 1400,
      );
      await tapText(tester, 'The match');
      expect(find.text("From the referee's report"), findsNWidgets(3));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapText(tester, 'From the app');
      expect(find.text('OJO 4: yellow, then red'), findsOneWidget);
    });

    testWidgets('the closed live log', (tester) async {
      await pump(
        tester,
        log,
        fixture: sentMatch,
        logs: FakeLiveLogs(
          LiveLog(
            events: {for (final e in _referee().events) e.id: e},
            stage: LiveStage.finished,
            byName: 'Yaw Mensah',
          ),
        ),
        height: 1000,
      );
      expect(find.text('Closed'), findsOneWidget);
      expect(find.textContaining('Y. Mensah (4th official)'), findsOneWidget);
      expect(find.text('Live, not final'), findsNothing);
      await _photo(tester, 'closed-log');
      await pump(tester, log, fixture: sentMatch);
      expect(find.text('Nothing was logged'), findsOneWidget);
    });
  });

  // ---------- "You are the commissioner" ----------

  group('one card, three jobs', () {
    Widget cardOf(Fixture f, DateTime now) => Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: CommissionerCard(fixture: f, now: now, isFa: false),
      ),
    );
    Widget card(DateTime now) => cardOf(_match(), now);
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
      expect(find.text('Yaw Mensah, 4th official, keeps it'), findsOneWidget);
      expect(find.text('Not here?'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      await _photo(tester, 'card-lock');
      await pump(tester, card, draft: const CommissionerReport());
      expect(find.text("24 of 24 checked, 1 doesn't match"), findsOneWidget);
      expect(
        find.text('1 of 8 sections done. Send it by Sun 10 Jan, 5:00 pm'),
        findsOneWidget,
      );
      expect(button('Continue the report'), findsOneWidget);
      await _photo(tester, 'card-after');
      await pump(
        tester,
        card,
        draft: const CommissionerReport(),
        now: DateTime(2027, 1, 10, 19),
      );
      expect(
        find.text(
          '1 of 8 sections done. It was due Sun 10 Jan, 5:00 pm. You can '
          'still send it',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          "Kwame Addo hasn't sent it yet. It was due Sun 10 Jan, 5:00 pm.",
        ),
        findsOneWidget,
      );
      await _photo(tester, 'card-late');
    });

    testWidgets('all done: See three times, and the referee\'s report', (
      tester,
    ) async {
      final f = _match(result: const MatchResult(score: (home: 1, away: 0)));
      final theirs = SentReport(
        report: _referee(),
        status: ReportStatus.submitted,
        refereeName: 'Kwame Addo',
        signedAt: _at(17, 20),
        sentAt: _at(17, 20),
      );
      SentCommissionerReport mine(CommissionerStatus s) =>
          SentCommissionerReport(
            report: _form(_full()).whole,
            status: s,
            writerName: 'Efua Quansah',
            signedAt: _at(17, 32),
            sentAt: _at(17, 32),
            returnReason: 'Which goal?',
          );
      await pump(
        tester,
        (now) => cardOf(f, now),
        fixture: f,
        reports: FakeReports(theirs),
        mine: FakeCommissionerReports(mine(CommissionerStatus.submitted)),
      );
      expect(find.text('See'), findsNWidgets(3));
      expect(find.text('Sent Sat 9 Jan, 5:32 pm'), findsOneWidget);
      expect(
        find.text('Kwame Addo sent it Sat 9 Jan, 5:20 pm. You can read it.'),
        findsOneWidget,
      );
      expect(button('Read it'), findsOneWidget);
      await _photo(tester, 'card-done');
      await pump(
        tester,
        (now) => cardOf(f, now),
        fixture: f,
        reports: FakeReports(theirs),
        mine: FakeCommissionerReports(mine(CommissionerStatus.returned)),
      );
      expect(find.text('The FA sent it back: "Which goal?"'), findsOneWidget);
      expect(button('Correct the report'), findsOneWidget);
      await pump(tester, card, draft: _full());
      expect(button('Read and sign'), findsOneWidget);
      expect(
        find.text('Kwame Addo has until Sun 10 Jan, 5:00 pm.'),
        findsOneWidget,
      );
      expect(button('Read it'), findsNothing);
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

  // ---------- No commissioner: the referee does it all (4d8) ----------

  group('a referee alone', () {
    const me = AppUser(
      uid: 'r1',
      role: UserRole.referee,
      displayName: 'Kwame Addo',
    );
    const only = MatchOfficials(
      fixtureId: 'm1',
      places: {
        OfficialPlace.referee: AppointedOfficial(uid: 'r1', name: 'Kwame Addo'),
      },
    );
    const none = MatchPlayerChecks(fixtureId: 'm1');
    final sentMatch = _match(
      result: const MatchResult(score: (home: 1, away: 0)),
    );
    FakeReports theirs() => FakeReports(
      SentReport(
        report: _referee(),
        status: ReportStatus.submitted,
        refereeName: 'Kwame Addo',
        signedAt: _at(17, 20),
        sentAt: _at(17, 20),
      ),
    );
    LiveLog logged(LiveStage stage) => LiveLog(
      events: {for (final e in _referee().events) e.id: e},
      stage: stage,
      byName: 'Kwame Addo',
      place: OfficialPlace.referee,
    );
    Widget Function(DateTime) card(Fixture f) =>
        (now) => Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: CommissionerCard(fixture: f, now: now, isFa: false),
          ),
        );
    Finder button(String text) => find.widgetWithText(FilledButton, text);
    void oneButton(String text) {
      expect(button(text), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);
    }

    testWidgets('the jobs in order, one button at a time', (tester) async {
      Future<void> at(
        DateTime now, {
        MatchPlayerChecks? checks,
        LiveLog? log,
        Fixture? f,
        FakeReports? reports,
        double width = 375,
        Brightness look = Brightness.light,
      }) => pump(
        tester,
        card(f ?? _match()),
        now: now,
        user: me,
        officials: only,
        checks: checks,
        logs: FakeLiveLogs(log),
        fixture: f,
        reports: reports,
        width: width,
        brightness: look,
      );
      // Long before: the FA may still appoint someone
      await at(_at(12, 30), checks: none);
      expect(find.byType(CommissionerCard), findsOneWidget);
      expect(find.textContaining('You are'), findsNothing);
      await at(_at(14, 10), checks: none);
      expect(find.text('You are the only official'), findsOneWidget);
      oneButton('Check players');
      await _photo(tester, 'alone-check');
      await at(_at(15, 50));
      oneButton('Open the live log');
      expect(
        find.text('Fill it in at half-time and at full time'),
        findsOneWidget,
      );
      expect(find.text('After the match'), findsOneWidget);
      expect(find.text('Next, when the match report is sent'), findsOneWidget);
      await _photo(tester, 'alone-half-time');
      // Full time in the log, before 2 hours are over
      await at(_at(16, 57), log: logged(LiveStage.finished));
      oneButton('Check the report');
      expect(
        find.text('Filled from your live log. Send it by Sun 10 Jan, 5:00 pm'),
        findsOneWidget,
      );
      await _photo(tester, 'alone-after');
      await at(_at(17, 30));
      oneButton('Write the report');
      expect(find.textContaining('from your notes'), findsOneWidget);
      await at(
        _at(17, 30),
        f: sentMatch,
        reports: theirs(),
        log: logged(LiveStage.finished),
      );
      oneButton('Write the report');
      expect(find.text('Done'), findsNWidgets(2));
      expect(find.text("The referee's match report"), findsNothing);
      await _photo(tester, 'alone-sent');
      await at(
        _at(17, 30),
        f: sentMatch,
        reports: theirs(),
        width: 320,
        look: Brightness.dark,
      );
      await _photo(tester, 'alone-sent-320-dark');
    });

    testWidgets('assistants or a 4th official are there: theirs stays theirs', (
      tester,
    ) async {
      final noCommissioner = _all.withPlace(OfficialPlace.commissioner, null);
      await pump(
        tester,
        card(_match()),
        now: _at(15, 10),
        user: me,
        officials: noCommissioner,
      );
      expect(
        find.text('You are the referee, with no commissioner'),
        findsOneWidget,
      );
      expect(find.text('Yaw Mensah, 4th official, keeps it'), findsOneWidget);
      expect(find.text('Not here?'), findsOneWidget);
      expect(button('Open the live log'), findsNothing);
      // The switch is off: three jobs
      await pump(
        tester,
        card(_match()),
        now: _at(15, 10),
        user: me,
        officials: only,
        on: false,
      );
      expect(find.text("Commissioner's report"), findsNothing);
      // With a commissioner none of it is the referee's
      await pump(tester, card(_match()), now: _at(15, 10), user: me);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.text('Players check'), findsNothing);
    });

    testWidgets('the live log, all of it at full time, then the report', (
      tester,
    ) async {
      final logs = FakeLiveLogs(logged(LiveStage.halfTime));
      Widget screen(DateTime now) => LiveLogScreen(fixtureId: 'm1', now: now);
      await pump(
        tester,
        screen,
        user: me,
        officials: only,
        now: _at(16, 58),
        logs: logs,
      );
      expect(find.text('Referee · Matchday 7'), findsOneWidget);
      await tester.tap(button('Start the second half'));
      await tester.pumpAndSettle();
      // Not now: it began long ago, and the report asks when
      expect(logs.server!.stage, LiveStage.second);
      expect(logs.server!.secondHalfAt, isNull);
      final early = FakeLiveLogs(logged(LiveStage.halfTime));
      await pump(
        tester,
        screen,
        user: me,
        officials: only,
        now: _at(16, 2),
        logs: early,
      );
      await tester.tap(button('Start the second half'));
      await tester.pumpAndSettle();
      expect(early.server!.secondHalfAt, _at(16, 2));
      await pump(
        tester,
        screen,
        user: me,
        officials: only,
        now: _at(16, 58),
        logs: FakeLiveLogs(logged(LiveStage.finished)),
      );
      expect(button('Finished. Check the report'), findsOneWidget);
    });

    testWidgets("the match report is sent: the commissioner's is next", (
      tester,
    ) async {
      Widget screen(DateTime now) =>
          MatchReportScreen(fixtureId: 'm1', now: now);
      await pump(
        tester,
        screen,
        user: me,
        officials: only,
        fixture: sentMatch,
        reports: theirs(),
        height: 900,
      );
      expect(find.text('This match had no commissioner'), findsOneWidget);
      expect(
        find.text(
          "So you send the commissioner's report too: 8 short sections. Send "
          'it by Sun 10 Jan, 4:56 pm.',
        ),
        findsOneWidget,
      );
      expect(button("Write the commissioner's report"), findsOneWidget);
      await _photo(tester, 'alone-report-sent');
      for (final (officials, on) in [(_all, true), (only, false)]) {
        await pump(
          tester,
          screen,
          user: me,
          officials: officials,
          on: on,
          fixture: sentMatch,
          reports: theirs(),
          height: 900,
        );
        expect(find.text('This match had no commissioner'), findsNothing);
      }
    });

    testWidgets('they write, sign and send it as the referee', (tester) async {
      final desk = FakeCommissionerReports();
      final form = CommissionerForm(
        fixture: _match(),
        report: const CommissionerReport(),
        officials: only,
        writerUid: 'r1',
      );
      final asked = ReportSection.values.expand(form.asks);
      expect(asked, isNot(contains(Ask.referee)));
      expect(asked, contains(Ask.control));
      final full = _full();
      await pump(
        tester,
        report,
        user: me,
        officials: only,
        fixture: sentMatch,
        reports: theirs(),
        mine: desk,
        draft: full,
        draftOf: 'r1',
        height: 3400,
      );
      await tapText(tester, 'Read and sign');
      await tester.tap(find.text('Tap here to sign'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Kwame Addo, referee'), findsOneWidget);
      await tapText(tester, 'Send to GEDFA');
      expect(desk.sent, hasLength(1));
      expect(desk.server!.place, OfficialPlace.referee);
      expect(desk.server!.writerId, 'r1');
      expect(desk.sent.single.rated, isEmpty);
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

        // Signing and after
        final mine = FakeCommissionerReports();
        await pump(
          tester,
          report,
          width: width,
          height: 900,
          brightness: b,
          draft: draft
              .note(Ask.whyLate, 'The corner flags were missing.')
              .withNotBack(true)
              .note(Ask.medic, 'Nobody came.'),
          mine: mine,
        );
        await tapText(tester, 'Read and sign');
        await _photo(tester, 'paper-top-$name');
        await tapText(tester, 'Tap here to sign');
        await _photo(tester, 'paper-signed-$name');
        await tapText(tester, 'Send to GEDFA');
        await _photo(tester, 'sent-$name');
      });
    }
  }
}
