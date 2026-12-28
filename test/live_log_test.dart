import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_writer.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_live_logs.dart';

// 4a2: the live log, and what the referee's report takes from it

MatchEvent goal(
  int id,
  String who,
  int minute, {
  String? assist,
  String team = 'h',
}) => MatchEvent(
  id: id,
  type: MatchEventType.goal,
  teamId: team,
  playerId: who,
  minute: minute,
  assistId: assist,
);
MatchEvent card(int id, String who, int minute, {String? reason}) => MatchEvent(
  id: id,
  type: MatchEventType.card,
  teamId: 'h',
  playerId: who,
  minute: minute,
  reason: reason,
);
LiveLog logOf(List<MatchEvent> events, {Map<int, int> added = const {}}) =>
    LiveLog(
      events: {for (final e in events) e.id: e},
      addedTime: added,
      byName: 'Nii Boateng',
    );
const empty = MatchReport(fixtureId: 'm1', homeId: 'h', awayId: 'a');

void main() {
  group('who keeps it', () {
    const fourth = AppointedOfficial(uid: 'u4', name: 'Nii Boateng');
    const com = AppointedOfficial(uid: 'uc', name: 'Esi Owusu');
    const ref = AppointedOfficial(uid: 'ur', name: 'Kwame Addo');
    test('the 4th official, else the commissioner, else the referee (4d8)', () {
      const both = MatchOfficials(
        fixtureId: 'm1',
        places: {
          OfficialPlace.referee: ref,
          OfficialPlace.fourth: fourth,
          OfficialPlace.commissioner: com,
        },
      );
      expect(isLiveLogger(both, 'u4'), isTrue);
      expect(isLiveLogger(both, 'uc'), isFalse);
      expect(isLiveLogger(both, 'ur'), isFalse);
      final none = both.withPlace(OfficialPlace.fourth, null);
      expect(isLiveLogger(none, 'uc'), isTrue);
      expect(liveLogPlace(none), OfficialPlace.commissioner);
      const alone = MatchOfficials(
        fixtureId: 'm1',
        places: {OfficialPlace.referee: ref},
      );
      expect(isLiveLogger(alone, 'ur'), isTrue);
      expect(liveLogPlace(alone), OfficialPlace.referee);
      expect(alone.isRefereeAlone('ur'), isTrue);
      expect(both.isRefereeAlone('ur'), isFalse);
      expect(both.commissionerDuty!.person.uid, 'uc');
      expect(
        const MatchOfficials(fixtureId: 'm1').doesCommissionerJobs(null),
        isFalse,
      );
      expect(isLiveLogger(null, 'u4'), isFalse);
    });

    test("the 4th official isn't here: the commissioner, until replaced", () {
      final missing = MatchOfficials.fromMap('m1', {
        'officials': {
          'referee': ref.toMap(),
          'fourth': fourth.toMap(),
          'commissioner': com.toMap(),
        },
        'officialIds': ['ur', 'u4', 'uc'],
        'fourthAbsent': {'by': 'uc', 'at': 'then'},
      });
      expect(isLiveLogger(missing, 'uc'), isTrue);
      expect(isLiveLogger(missing, 'u4'), isFalse);
      expect(liveLogPlace(missing), OfficialPlace.commissioner);
      // The FA changes another place: the mark stays, as it was saved
      final other = missing.withPlace(OfficialPlace.referee, null);
      expect(other.toMap(season: 's', by: 'fa')['fourthAbsent'], {
        'by': 'uc',
        'at': 'then',
      });
      // A new 4th official starts clean
      final next = missing.withPlace(
        OfficialPlace.fourth,
        const AppointedOfficial(uid: 'u5', name: 'Yaw Mensah'),
      );
      expect(isLiveLogger(next, 'u5'), isTrue);
      expect(next.fourthAbsent, isNull);
    });
  });

  group("the referee's report", () {
    final log = logOf(
      [goal(1000, 'p9', 23, assist: 'p8'), card(1001, 'p4', 31)],
      added: {0: 2},
    );

    test('a card needs no reason in the log, but does in the report', () {
      const live = MatchReport(
        fixtureId: 'm1',
        homeId: 'h',
        awayId: 'a',
        live: true,
      );
      expect(live.needsReason(card(1, 'p4', 31)), isFalse);
      expect(empty.needsReason(card(1, 'p4', 31)), isTrue);
    });

    test('later entries wait; nothing the referee wrote changes', () {
      var report = empty.take(log.events.values);
      expect(newsFromLog(report, log), isEmpty);
      // The referee corrects the scorer, then the log goes on
      report = report.withEvent(goal(1000, 'p10', 24));
      final later = logOf([
        ...log.events.values,
        goal(1002, 'p11', 66),
        goal(1003, 'p9', 70),
      ]);
      final news = newsFromLog(report, later);
      expect([for (final n in news) n.event.id], [1002, 1003]);
      expect(news.every((n) => n.isFresh), isTrue);
      expect(report.events.firstWhere((e) => e.id == 1000).playerId, 'p10');
      report = report.take([for (final n in news) n.event]);
      expect(report.events, hasLength(4));
      expect(newsFromLog(report, later), isEmpty);
    });

    test('what the referee wrote already is marked (within 3 minutes)', () {
      final report = empty.withEvent(goal(1, 'p11', 66));
      final news = newsFromLog(
        report,
        logOf([goal(2000, 'p11', 68), goal(2001, 'p11', 75)]),
      );
      expect(news[0].mine?.minuteText, "66'");
      expect(news[0].isFresh, isFalse);
      expect(news[1].isFresh, isTrue);
    });

    test('two real goals of one player, 2 minutes apart, are both new', () {
      final report = empty.take([goal(1000, 'p9', 60)]);
      final news = newsFromLog(
        report,
        logOf([goal(1000, 'p9', 60), goal(1001, 'p9', 62)]),
      );
      expect(news.single.isFresh, isTrue);
    });

    test('an entry corrected in the log is offered, never doubled', () {
      final report = empty.take(log.events.values);
      final fixed = logOf([goal(1000, 'p7', 23), card(1001, 'p4', 31)]);
      final n = newsFromLog(report, fixed).single;
      expect((n.changed, n.isFresh, n.mine?.playerId), (true, false, 'p9'));
      final used = report.take([n.event]);
      expect(used.events, hasLength(2)); // it took the old one's place
      expect(newsFromLog(used, fixed), isEmpty);
    });

    test('Skip: it leaves the box for good, the report stays', () {
      final report = empty.withEvent(goal(1, 'p11', 66));
      final theirs = logOf([goal(2000, 'p11', 68)]);
      final after = report.skip(newsFromLog(report, theirs).single.event);
      expect(newsFromLog(after, theirs), isEmpty);
      expect(after.events.single.minute, 66);
      // Skipping a correction keeps what the referee has
      final taken = empty.take([goal(1000, 'p9', 23)]);
      final fixed = logOf([goal(1000, 'p7', 23)]);
      final kept = taken.skip(newsFromLog(taken, fixed).single.event);
      expect(kept.events.single.playerId, 'p9');
      expect(newsFromLog(kept, fixed), isEmpty);
    });

    test('what the referee removed stays away, even when corrected', () {
      final report = empty.take(log.events.values).withoutEvent(1001);
      expect(newsFromLog(report, log), isEmpty);
      final fixed = logOf([
        log.events[1000]!,
        card(1001, 'p4', 31, reason: 'Dissent'),
      ]);
      expect(newsFromLog(report, fixed), isEmpty);
    });

    test("added time: only a half the referee hasn't written", () {
      final late = logOf([], added: {0: 2, 1: 5});
      final report = empty.copyWith(addedTime: {0: 3}).withLogTimes(late);
      expect(report.addedTime, {0: 3, 1: 5});
    });

    test('the draft remembers what came from the log', () {
      final saved = MatchReport.fromMap(
        jsonDecode(jsonEncode(empty.take(log.events.values).toMap())),
      )!;
      expect(newsFromLog(saved, log), isEmpty);
    });
  });

  test("two phones: only this phone's unsent entries go on top", () {
    final server = logOf([goal(1, 'p1', 10), goal(2, 'p2', 20)]);
    final mine = LiveLog(
      events: {1: goal(1, 'p9', 10), 3: goal(3, 'p3', 30)},
      stage: LiveStage.halfTime,
    );
    final m = LiveLog.merge(server, mine, {'2', '3'});
    expect(m.events[1]!.playerId, 'p1'); // not waiting: GEDFA's
    expect(m.events.keys, [1, 3]); // 2 was removed here, 3 added here
    expect(m.stage, LiveStage.first);
    expect(LiveLog.merge(server, mine, {'period'}).stage, LiveStage.halfTime);
  });

  group('sending', () {
    late SharedPreferences prefs;
    late FakeLiveLogs gedfa;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      gedfa = FakeLiveLogs();
    });

    Future<ProviderContainer> app({String uid = 'u4'}) async {
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appUserProvider.overrideWith(
            (ref) => Stream.value(AppUser(uid: uid, role: UserRole.referee)),
          ),
          liveLogRepositoryProvider.overrideWithValue(gedfa),
        ],
      );
      addTearDown(c.dispose);
      c.listen(appUserProvider, (_, _) {});
      await c.read(appUserProvider.future);
      return c;
    }

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 20));
    LiveLogWriter open(ProviderContainer c) {
      c.listen(liveLogWriterProvider('m1'), (_, _) {});
      return c.read(liveLogWriterProvider('m1').notifier)..open(
        const AppointedOfficial(uid: 'u4', name: 'Nii Boateng'),
        OfficialPlace.fourth,
        const {},
      );
    }

    LiveLogState look(ProviderContainer c) =>
        c.read(liveLogWriterProvider('m1'));

    test('an entry is saved here, sent, and then synced', () async {
      final c = await app();
      final id = open(c).put(goal(1, 'p9', 23));
      expect(id, greaterThan(1700000000000)); // the time, not 1
      expect(look(c).isSynced, isFalse);
      expect(look(c).log.events.keys, [id]); // seen at once
      await settle();
      expect(look(c).isSynced, isTrue);
      expect(gedfa.server!.events[id]!.playerId, 'p9');
      expect(gedfa.server!.byName, 'Nii Boateng');
    });

    test('no signal, app closed: the next opening sends it all', () async {
      gedfa.loseSignal();
      final c = await app();
      final w = open(c);
      final id = w.put(goal(1, 'p9', 23));
      final gone = w.put(goal(2, 'p7', 30));
      w
        ..remove(gone)
        ..setPeriod(stage: LiveStage.halfTime, addedTime: {0: 2});
      await settle();
      expect(gedfa.server, isNull);
      expect(look(c).pending, {'$id', '$gone', 'period'});
      c.dispose();

      final again = FakeLiveLogs();
      gedfa = again;
      final c2 = await app();
      c2.listen(liveLogResumeProvider, (_, _) {}); // what the app does
      await settle();
      expect(again.server!.events.keys, [id]);
      expect(again.server!.stage, LiveStage.halfTime);
      expect(again.server!.addedTime, {0: 2});
      expect(look(c2).isSynced, isTrue);
      expect(again.server!.byName, 'Nii Boateng');
    });

    test('corrected while on its way: the newest one wins', () async {
      gedfa.loseSignal();
      final c = await app();
      final w = open(c);
      final id = w.put(goal(1, 'p9', 23));
      w.put(goal(id, 'p10', 24));
      gedfa.signalBack();
      await settle();
      expect(gedfa.server!.events[id]!.playerId, 'p10');
      expect(look(c).isSynced, isTrue);
    });

    test('refused: it stays on the phone, and can be tried again', () async {
      gedfa.refuse = true;
      final c = await app();
      final id = open(c).put(goal(1, 'p9', 23));
      await settle();
      expect((look(c).refused, look(c).isSynced), (true, false));
      expect(look(c).log.events.keys, [id]);
      gedfa.refuse = false;
      c.read(liveLogWriterProvider('m1').notifier).retry();
      await settle();
      expect((look(c).refused, look(c).isSynced), (false, true));
    });

    test("another person on this phone never sends or sees it", () async {
      gedfa.loseSignal();
      final c = await app();
      open(c).put(goal(1, 'p9', 23));
      await settle();
      c.dispose();
      gedfa = FakeLiveLogs();
      final other = await app(uid: 'u9');
      other.listen(liveLogResumeProvider, (_, _) {});
      open(other);
      await settle();
      expect(gedfa.saves, isEmpty);
      expect(look(other).log.isEmpty, isTrue);
    });
  });
}
