import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';

// 4a3: how the match ended, penalties, and the last check

final _day = DateTime(2026, 12, 19, 15);

Fixture _match({bool cup = false}) {
  const kit = KitChoice(
    slot: KitSlot.home,
    kit: Kit(primary: Colors.red, shorts: Colors.white, socks: Colors.red),
    raw: {},
  );
  return Fixture(
    id: 'm1',
    season: '2026-27',
    competitionId: cup ? 'cup1' : '2026-27_division-league',
    category: Competition.division,
    round: 7,
    home: const FixtureSide(
      id: 'h',
      name: 'Royal Unique FC',
      shortName: 'RUF',
      colour: Colors.red,
    ),
    away: const FixtureSide(
      id: 'a',
      name: 'Ojobi Rangers',
      shortName: 'OJO',
      colour: Colors.white,
    ),
    kits: const MatchKits(home: kit, away: kit, homeGk: kit, awayGk: kit),
    kickoffAt: _day,
    venue: 'Ojobi Park',
    status: FixtureStatus.scheduled,
  );
}

const _squad = ReportSquad(
  players: [
    ReportPlayer(id: 'p1', name: 'Yaw Sarpong', number: 11, starter: true),
    ReportPlayer(id: 'p2', name: 'Sam Arthur', number: 4, starter: true),
    ReportPlayer(id: 'p3', name: 'Ray Otoo', number: 13, starter: false),
  ],
);
MatchEvent _goal(int id, String team, int minute) => MatchEvent(
  id: id,
  type: MatchEventType.goal,
  teamId: team,
  playerId: 'p1',
  minute: minute,
);
MatchReport _report(
  List<MatchEvent> events, {
  ReportEnd? end,
  Map<int, int>? added,
}) => MatchReport(
  fixtureId: 'm1',
  homeId: 'h',
  awayId: 'a',
  squads: const {'h': _squad, 'a': _squad},
  events: events,
  addedTime: added ?? const {0: 2, 1: 5},
  end:
      end ??
      ReportEnd(
        times: {
          ReportTime.kickOff: _day,
          ReportTime.secondHalf: _day.add(const Duration(hours: 1)),
          ReportTime.finalWhistle: _day.add(const Duration(minutes: 112)),
        },
      ),
);
({List<String> ok, List<String> todo}) _check(
  MatchReport r, {
  bool cup = false,
}) {
  final all = reportChecks(
    r,
    fixture: _match(cup: cup),
    clock: MatchClock(extraTime: r.playedExtraTime),
    subsBase: 5,
  );
  return (
    ok: [
      for (final c in all)
        if (c.ok) c.text,
    ],
    todo: [
      for (final c in all)
        if (!c.ok) c.text,
    ],
  );
}

void main() {
  group('how it ended', () {
    const clock = MatchClock();
    test('each ending asks for what it needs', () {
      expect(const ReportEnd().problem(clock), isNull);
      var e = const ReportEnd().withEnding(MatchEnding.abandoned);
      expect(e.problem(clock), 'Pick or type a reason');
      e = e.copyWith(reason: 'Crowd trouble');
      expect(e.problem(clock), 'The minute goes from 1 to 90');
      expect(e.withMinute(64).problem(clock), isNull);
      e = e.withEnding(MatchEnding.noShow);
      expect((e.reason, e.minute), (null, null)); // starts clean
      expect(e.problem(clock), 'Choose the team');
      e = e.copyWith(teamId: ReportEnd.bothTeams, reason: 'Transport');
      expect(e.problem(clock), isNull);
      e = e.withEnding(MatchEnding.walkover).copyWith(teamId: 'a');
      expect(e.minute, 0); // refused to start
      expect(e.copyWith(reason: ' ').problem(clock), 'Pick or type a reason');
    });

    test('halves played before it stopped', () {
      MatchReport at(int m) => _report(
        [],
        end: const ReportEnd().withEnding(MatchEnding.abandoned).withMinute(m),
      );
      expect(at(20).halvesBeforeStop(clock), 0);
      expect(at(64).halvesBeforeStop(clock), 1);
      expect(_report([]).halvesBeforeStop(clock), isNull);
    });

    test('the draft keeps it all', () {
      final end = ReportEnd(
        ending: MatchEnding.abandoned,
        reason: 'Heavy rain',
        minute: 64,
        afterNinety: AfterNinety.penalties,
        awayKicksFirst: true,
        kicks: const [true, false],
        times: {ReportTime.kickOff: _day},
        incidents: const ['Crowd trouble'],
        ownIncident: 'A dog on the pitch',
        notes: 'The gate was locked.',
      );
      final r = MatchReport.fromMap(
        jsonDecode(jsonEncode(_report([], end: end).toMap())),
      )!;
      expect(r.end.toMap(), end.toMap());
      // A draft from before 4a3 still opens
      final old = _report([]).toMap()..remove('end');
      expect(MatchReport.fromMap(old)!.end.finished, isTrue);
    });
  });

  group('penalties', () {
    Shootout s(String kicks, {bool awayFirst = false}) => Shootout([
      for (final c in kicks.split('')) c == '1',
    ], awayFirst: awayFirst);
    test('it stops when a team cannot be caught', () {
      expect(s('').isOver, isFalse);
      expect(s('101010').isOver, isTrue); // 3–0, two kicks left
      expect(s('101010').homeWon, isTrue);
      expect(s('10101').isOver, isFalse); // 3–0 with three left
      expect(s('1111111111').isOver, isFalse); // 5–5
    });
    test('then one each until they differ, never after one kick', () {
      expect(s('11111111111').isOver, isFalse);
      final over = s('111111111110');
      expect((over.isOver, over.homeWon), (true, true));
      expect(over.score(home: true), 6);
    });
    test('the away team may kick first', () {
      final x = s('1', awayFirst: true);
      expect((x.score(home: false), x.homeIsNext), (1, true));
      expect(s('', awayFirst: true).homeIsNext, isFalse);
    });
  });

  group('a cup match', () {
    const clock = MatchClock();
    test('level after 90: what came next; a league match never asks', () {
      final level = _report([_goal(1, 'h', 10), _goal(2, 'a', 80)]);
      expect(level.needsAfterNinety(cup: true, clock: clock), isTrue);
      expect(level.needsAfterNinety(cup: false, clock: clock), isFalse);
      expect(_match().isCupMatch, isFalse);
      expect(_match(cup: true).isCupMatch, isTrue);
      final et = level.copyWith(
        end: level.end.copyWith(afterNinety: AfterNinety.extraTime),
      );
      expect(et.goesToPenalties(cup: true, clock: clock), isTrue);
      expect(
        et
            .withEvent(_goal(3, 'h', 118))
            .goesToPenalties(cup: true, clock: clock),
        isFalse,
      );
    });
    test('the check names the winner, or what is missing', () {
      final level = _report([]);
      expect(_check(level, cup: true).todo, [
        'The score is level: was there extra time, or penalties?',
      ]);
      final pens = level.copyWith(
        end: level.end.copyWith(
          afterNinety: AfterNinety.penalties,
          kicks: [false, true, false, true, false, true],
        ),
      );
      expect(
        _check(pens, cup: true).ok,
        contains('Ojobi Rangers won 3–0 on penalties'),
      );
    });
  });

  group('the last check', () {
    test('all right', () {
      final c = _check(_report([_goal(1, 'h', 10)]));
      expect(c.todo, isEmpty);
      expect(c.ok, [
        'Score 1–0, and every goal has a scorer',
        'Added time: +2 and +5',
        'Substitutions: RUF 0 of 5, OJO 0 of 5',
        'Final whistle at 4:52 pm',
      ]);
    });

    test('what is still missing', () {
      final c = _check(
        _report(
          [
            const MatchEvent(
              id: 1,
              type: MatchEventType.card,
              teamId: 'a',
              playerId: 'p2',
              minute: 31,
            ),
            const MatchEvent(
              id: 2,
              type: MatchEventType.sub,
              teamId: 'a',
              playerId: 'p1',
              onId: 'p3',
              minute: 60,
              reason: 'Head injury',
            ),
          ],
          added: {0: 2},
          end: const ReportEnd(ownIncident: ''),
        ),
      );
      expect(c.todo, [
        "OJO 4, 31': the yellow card needs a reason",
        'Added time is missing: second half',
        'The time of the final whistle is missing',
        'Type the incident, or untick it',
      ]);
      expect(
        c.ok,
        contains(
          'Substitutions: RUF 0 of 6, OJO 0 of 5 and 1 concussion '
          'substitute',
        ),
      );
    });

    test('abandoned: one half of added time, nothing after it stopped', () {
      final r = _report(
        [_goal(1, 'h', 70)],
        added: {0: 1},
        end: ReportEnd(
          ending: MatchEnding.abandoned,
          reason: 'Crowd trouble',
          minute: 64,
          times: {ReportTime.finalWhistle: _day.add(const Duration(hours: 1))},
        ),
      );
      final c = _check(r);
      expect(c.todo, ["RUF 11, 70': after the match stopped at 64'"]);
      expect(c.ok.first, "Abandoned at 64': Crowd trouble");
      expect(c.ok, contains('Added time: +1'));
    });

    test('a team that never came: nothing else is asked', () {
      final c = _check(
        _report(
          [],
          added: {},
          end: const ReportEnd(
            ending: MatchEnding.noShow,
            teamId: 'a',
            reason: 'Transport',
          ),
        ),
      );
      expect(c.ok, ["Ojobi Rangers didn't turn up: Transport"]);
      expect(c.todo, isEmpty);
    });

    test('times in the wrong order', () {
      final r = _report(
        [],
        end: ReportEnd(
          times: {
            ReportTime.kickOff: _day,
            ReportTime.finalWhistle: _day.subtract(const Duration(hours: 1)),
          },
        ),
      );
      expect(_check(r).todo, ['The times are not in order']);
    });

    test('half-time comes between kick-off and the second half', () {
      ReportEnd at(int minutes) => ReportEnd(
        times: {
          ReportTime.kickOff: _day,
          ReportTime.halfTime: _day.add(Duration(minutes: minutes)),
          ReportTime.secondHalf: _day.add(const Duration(minutes: 60)),
          ReportTime.finalWhistle: _day.add(const Duration(minutes: 112)),
        },
      );
      expect(_check(_report([], end: at(47))).todo, isEmpty);
      expect(_check(_report([], end: at(65))).todo, [
        'The times are not in order',
      ]);
      expect(ReportEnd.fromMap(at(47).toMap()).toMap(), at(47).toMap());
    });
  });
}
