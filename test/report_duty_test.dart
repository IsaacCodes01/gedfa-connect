import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_commissioner_reports.dart';
import 'fake_match_reports.dart';

// 4b2: the 24 hours, and who is reminded

final _kick = DateTime(2027, 1, 9, 15);

Fixture _match(
  String id, {
  DateTime? at,
  MatchResult? result,
  FixtureStatus status = FixtureStatus.scheduled,
}) {
  const kit = KitChoice(
    slot: KitSlot.home,
    kit: Kit(primary: Colors.red, shorts: Colors.white, socks: Colors.red),
    raw: {},
  );
  return Fixture(
    id: id,
    season: '2026-27',
    competitionId: '2026-27_division-league',
    category: Competition.division,
    round: 7,
    home: const FixtureSide(
      id: 'h',
      name: 'Royal',
      shortName: 'RUF',
      colour: Colors.red,
    ),
    away: const FixtureSide(
      id: 'a',
      name: 'Ojobi',
      shortName: 'OJO',
      colour: Colors.white,
    ),
    kits: const MatchKits(home: kit, away: kit, homeGk: kit, awayGk: kit),
    kickoffAt: at ?? _kick,
    venue: 'Ojobi Park',
    status: status,
    result: result,
  );
}

const _ref = AppointedOfficial(uid: 'r1', name: 'Kwame Addo');
MatchOfficials _with(String id, [AppointedOfficial who = _ref]) =>
    MatchOfficials(fixtureId: id, places: {OfficialPlace.referee: who});

const _com = AppointedOfficial(uid: 'r1', name: 'Efua Quansah');
MatchOfficials _byCom(String id, [AppointedOfficial who = _com]) =>
    MatchOfficials(fixtureId: id, places: {OfficialPlace.commissioner: who});

/// Division only, from the morning of the match.
final _on = LeagueSettings(
  commissionerSpells: {
    Competition.division: ReportSpell(from: DateTime(2027, 1, 9, 8)),
  },
);

void main() {
  // Kick-off 3 pm, counted as over at 5 pm, due the next day at 5 pm
  DateTime after(int hours, [int minutes = 0]) =>
      _kick.add(Duration(hours: hours, minutes: minutes));
  List<ReportDuty> duties(DateTime now, {Fixture? f, String? only}) =>
      ReportDuty.of([f ?? _match('m1')], {'m1': _with('m1')}, now, only: only);

  test('from the end of the match until the report is sent', () {
    expect(duties(after(1)), isEmpty); // still playing
    expect(duties(after(3)).single.dueText, 'Sun 10 Jan, 5:00 pm');
    const sent = MatchResult(score: (home: 1, away: 0));
    expect(duties(after(3), f: _match('m1', result: sent)), isEmpty);
    expect(
      duties(after(3), f: _match('m1', status: FixtureStatus.cancelled)),
      isEmpty,
    );
  });

  test('only with a referee; one referee sees only their own', () {
    expect(ReportDuty.of([_match('m1')], {}, after(3)), isEmpty);
    expect(duties(after(3), only: 'r1'), hasLength(1));
    expect(duties(after(3), only: 'r9'), isEmpty);
  });

  test('matches from before the reports came are left alone', () {
    final old = _match('m1', at: DateTime(2026, 12, 19, 15));
    expect(duties(after(300), f: old), isEmpty);
  });

  test('how long: hours, minutes, late, days', () {
    final d = duties(after(3)).single;
    expect(d.left(after(3)), '23 h left');
    expect(d.left(after(25, 15)), '45 min left');
    expect(d.left(after(28)), '2 h late');
    expect(d.left(after(26 + 72)), '3 days late');
    expect((d.isSoon(after(22)), d.isSoon(after(23))), (false, true));
    expect((d.isLate(after(25, 59)), d.isLate(after(26))), (false, true));
  });

  test("the referee's reminders: after it, 3 hours left, late", () {
    final d = duties(after(3)).single;
    List<NotificationKind> kinds(DateTime now) => [
      for (final n in d.reminders(now)) n.kind,
    ];
    expect(kinds(after(3)), [NotificationKind.reportToWrite]);
    expect(kinds(after(23)), hasLength(2));
    expect(kinds(after(26)), [
      NotificationKind.reportToWrite,
      NotificationKind.reportDueSoon,
      NotificationKind.reportLate,
    ]);
    final late_ = d.reminders(after(26)).last;
    expect(late_.title, 'Your match report is late');
    expect(
      late_.body,
      'RUF v OJO was due Sun 10 Jan, 5:00 pm. Send it as soon as you can.',
    );
    expect(late_.updatedAt, d.dueAt); // "read" works like any other note
    expect(d.lateNote(after(25)), isNull);
    expect(
      d.lateNote(after(27))!.body,
      'RUF v OJO, Kwame Addo, referee. It was due Sun 10 Jan, 5:00 pm.',
    );
  });

  group("the commissioner's (4d6)", () {
    List<ReportDuty> owed(
      DateTime now, {
      Fixture? f,
      String? only,
      Set<String> sent = const {},
      LeagueSettings? settings,
      Map<String, MatchOfficials>? officials,
    }) => ReportDuty.commissionersOf(
      [f ?? _match('m1')],
      officials ?? {'m1': _byCom('m1')},
      now,
      settings: settings ?? _on,
      sent: sent,
      only: only,
    );

    test('the same 24 hours, also when the referee has sent theirs', () {
      expect(owed(after(1)), isEmpty);
      expect(owed(after(3)).single.dueText, 'Sun 10 Jan, 5:00 pm');
      const result = MatchResult(score: (home: 1, away: 0));
      expect(owed(after(3), f: _match('m1', result: result)), hasLength(1));
      expect(owed(after(3), sent: {'m1'}), isEmpty);
      expect(
        owed(after(3), f: _match('m1', status: FixtureStatus.postponed)),
        isEmpty,
      );
      expect(owed(after(3), only: 'r1'), hasLength(1));
      expect(owed(after(3), only: 'r9'), isEmpty);
      expect(
        owed(after(3), officials: {'m1': const MatchOfficials(fixtureId: 'm1')}),
        isEmpty,
      );
    });

    test('no commissioner: the referee owes it, and it says which (4d8)', () {
      const alone = MatchOfficials(
        fixtureId: 'm1',
        places: {
          OfficialPlace.referee: AppointedOfficial(uid: 'r1', name: 'Kwame A'),
        },
      );
      final f = _match('m1');
      final d = ReportDuty.commissionersOf(
        [f],
        {'m1': alone},
        f.kickoffAt!.add(const Duration(hours: 27)),
        settings: LeagueSettings(
          commissionerSpells: {f.category: ReportSpell(from: DateTime(2026))},
        ),
        sent: const {},
        only: 'r1',
      ).single;
      expect((d.isCommissioner, d.person.uid), (true, 'r1'));
      expect(d.role, "referee, for the commissioner's report");
      final note = d.lateNote(f.kickoffAt!.add(const Duration(hours: 27)))!;
      expect(note.names.single, contains(d.role));
    });

    test('only where the switch was on at kick-off', () {
      expect(owed(after(3), settings: const LeagueSettings()), isEmpty);
      LeagueSettings from(DateTime day) => LeagueSettings(
        commissionerSpells: {Competition.division: ReportSpell(from: day)},
      );
      // Switched on in the second half: this match owes nothing
      expect(owed(after(3), settings: from(after(1))), isEmpty);
      expect(owed(after(3), settings: from(_kick)), hasLength(1));
    });

    test('the reminders say which report', () {
      final d = owed(after(3)).single;
      expect(
        [for (final n in d.reminders(after(26))) n.kind],
        [
          NotificationKind.commissionerToWrite,
          NotificationKind.commissionerDueSoon,
          NotificationKind.commissionerLate,
        ],
      );
      expect(
        d.reminders(after(26)).last.title,
        "Your commissioner's report is late",
      );
      expect(d.lateNote(after(25)), isNull);
      expect(
        d.lateNote(after(27))!.body,
        'RUF v OJO, Efua Quansah, commissioner. It was due Sun 10 Jan, '
        '5:00 pm.',
      );
    });
  });

  group('who gets them', () {
    Future<ProviderContainer> app(
      UserRole role,
      DateTime now, {
      Map<String, MatchOfficials>? officials,
      FakeCommissionerReports? commissioner,
      LeagueSettings settings = const LeagueSettings(),
    }) async {
      final all = officials ?? {'m1': _with('m1'), 'm2': _with('m2')};
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [
          groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
          sharedPreferencesProvider.overrideWithValue(prefs),
          minuteProvider.overrideWithValue(now),
          appUserProvider.overrideWith(
            (ref) => Stream.value(AppUser(uid: 'r1', role: role)),
          ),
          seasonFixturesProvider.overrideWith(
            (ref) => Stream.value([_match('m1'), _match('m2')]),
          ),
          myAppointmentsProvider.overrideWith((ref) => Stream.value(all)),
          seasonOfficialsProvider.overrideWith((ref) => Stream.value(all)),
          leagueSettingsProvider.overrideWith((ref) => Stream.value(settings)),
          commissionerReportRepositoryProvider.overrideWithValue(
            commissioner ?? FakeCommissionerReports(),
          ),
          matchReportRepositoryProvider.overrideWithValue(FakeReports()),
        ],
      );
      addTearDown(c.dispose);
      c.listen(reportBellProvider, (_, _) {});
      // Each list opens the next: give them all time to arrive
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return c;
    }

    test('the referee, until the report is signed on this phone', () async {
      final c = await app(UserRole.referee, after(3));
      expect(c.read(myReportDutiesProvider), hasLength(2));
      expect(c.read(reportBellProvider), hasLength(2));
      await c
          .read(reportDraftProvider('m1').notifier)
          .save(
            const MatchReport(
              fixtureId: 'm1',
              homeId: 'h',
              awayId: 'a',
            ).signed(after(3), 'Kwame Addo'),
          );
      expect(c.read(myReportDutiesProvider).single.fixture.id, 'm2');
    });

    final both = {'m1': _byCom('m1'), 'm2': _byCom('m2')};
    Set<String> bell(ProviderContainer c) => {
      for (final n in c.read(reportBellProvider)) n.id,
    };

    test('the commissioner, until it is signed or sent', () async {
      final desk = FakeCommissionerReports(
        SentCommissionerReport(
          report: const CommissionerReport(),
          status: CommissionerStatus.submitted,
          writerName: 'Efua Quansah',
          writerId: 'r1',
          signedAt: after(3),
        ),
      );
      final c = await app(
        UserRole.referee,
        after(3),
        officials: both,
        settings: _on,
        commissioner: desk, // m1 is sent
      );
      expect(bell(c), {'commissionerToWrite_m2'});
      await c
          .read(commissionerDraftProvider('m2').notifier)
          .save(const CommissionerReport().signed(after(3), 'Efua Quansah'));
      expect(bell(c), isEmpty);
    });

    test('an FA official as commissioner: their own reminders, and no note '
        'about themselves', () async {
      final c = await app(
        UserRole.faAdmin,
        after(27),
        officials: {
          'm1': _byCom('m1'),
          'm2': _byCom('m2', const AppointedOfficial(uid: 'x', name: 'Ama')),
        },
        settings: _on,
      );
      expect(bell(c), {
        'commissionerToWrite_m1',
        'commissionerDueSoon_m1',
        'commissionerLate_m1',
        'commissionerLateFa_m2',
      });
      expect(c.read(lateCommissionerReportsProvider), hasLength(2));
    });

    test("the list didn't open: nobody is told a report is late", () async {
      for (final role in [UserRole.faAdmin, UserRole.referee]) {
        final c = await app(
          role,
          after(27),
          officials: both,
          settings: _on,
          commissioner: FakeCommissionerReports()..listFails = true,
        );
        expect(bell(c), isEmpty);
      }
    });

    test('the FA, only once it is late; a club never', () async {
      var c = await app(UserRole.faAdmin, after(20));
      expect(c.read(reportBellProvider), isEmpty);
      c = await app(UserRole.faAdmin, after(27));
      expect(
        {for (final n in c.read(reportBellProvider)) n.kind},
        {NotificationKind.reportLateFa},
      );
      c = await app(UserRole.teamAdmin, after(27));
      expect(c.read(reportBellProvider), isEmpty);
      expect(c.read(lateReportsProvider), isEmpty);
    });
  });
}
