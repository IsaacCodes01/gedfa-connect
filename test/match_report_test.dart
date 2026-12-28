import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';

// 4a1: the referee's report, worked out from its events

ReportSquad _squad(String p) => ReportSquad(
  players: [
    for (var i = 1; i <= 18; i++)
      ReportPlayer(
        id: '$p$i',
        name: '$p player $i',
        number: i,
        starter: i < 12,
      ),
  ],
  officials: const [
    ReportOfficial(id: 'official-1', name: 'Kofi Coach', role: 'Head coach'),
  ],
);

final _empty = MatchReport(
  fixtureId: 'm',
  homeId: 'h',
  awayId: 'a',
  squads: {'h': _squad('h'), 'a': _squad('a')},
);

const _clock = MatchClock();

MatchEvent _goal(
  int id,
  String team,
  int no,
  int min, {
  int plus = 0,
  GoalKind kind = GoalKind.open,
  String? assist,
}) => MatchEvent(
  id: id,
  type: MatchEventType.goal,
  teamId: team,
  playerId: '$team$no',
  minute: min,
  added: plus,
  goal: kind,
  assistId: assist,
);

MatchEvent _sub(int id, String team, int off, int on, int min, {String? why}) =>
    MatchEvent(
      id: id,
      type: MatchEventType.sub,
      teamId: team,
      playerId: '$team$off',
      onId: '$team$on',
      minute: min,
      reason: why,
    );

MatchEvent _card(
  int id,
  String team,
  String who,
  int min, {
  CardColour c = CardColour.yellow,
  String? why,
}) => MatchEvent(
  id: id,
  type: MatchEventType.card,
  teamId: team,
  playerId: who,
  minute: min,
  card: c,
  reason: why,
);

MatchReport _with(List<MatchEvent> events) => _empty.copyWith(events: events);

String? _problem(MatchReport r, MatchEvent e, {bool entering = true}) =>
    r.problemOf(e, clock: _clock, subsBase: 5, entering: entering);

void main() {
  group('HT5: header, free kick, penalty missed', () {
    MatchEvent miss(int id, String team, int no, int min) => MatchEvent(
      id: id,
      type: MatchEventType.miss,
      teamId: team,
      playerId: '$team$no',
      minute: min,
    );

    test('a header and a free kick count; a missed penalty never does', () {
      final r = _with([
        _goal(1, 'h', 9, 10, kind: GoalKind.header, assist: 'h7'),
        _goal(2, 'a', 9, 20, kind: GoalKind.freeKick),
        miss(3, 'h', 9, 30),
      ]);
      expect(r.score(), (1, 1));
      expect(r.stateOf('h', 'h9').goals, 1);
      expect(r.isHomeSide(r.events.last), isTrue); // on their own side
      expect(
        [for (final e in r.timeline) e.kindText],
        ['Header', 'Free kick', 'Penalty missed'],
      );
    });

    test('an assist: open play and header only', () {
      expect(
        [
          for (final k in GoalKind.values)
            if (k.canHaveAssist) k,
        ],
        [GoalKind.open, GoalKind.header],
      );
      expect(miss(1, 'h', 9, 10).canHaveAssist, isFalse);
    });

    test('saved and read back; a goal from before HT5 is open play', () {
      for (final e in [
        _goal(1, 'h', 9, 10, kind: GoalKind.header, assist: 'h7'),
        _goal(2, 'a', 9, 20, kind: GoalKind.freeKick),
        miss(3, 'h', 9, 30),
      ]) {
        expect(MatchEvent.fromMap(e.toMap())!.fingerprint, e.fingerprint);
      }
      // Just what the rules let in, and nothing else
      expect(miss(3, 'h', 9, 30).toMap(), {
        'id': 3,
        'type': 'miss',
        'teamId': 'h',
        'playerId': 'h9',
        'minute': 30,
      });
      expect(
        _goal(2, 'a', 9, 20, kind: GoalKind.freeKick).toMap()['goal'],
        'freeKick',
      );
      final old = _goal(1, 'h', 9, 10).toMap()..remove('goal');
      expect(MatchEvent.fromMap(old)!.goal, GoalKind.open);
    });

    test('only someone on the pitch takes a penalty', () {
      expect(_problem(_empty, miss(1, 'h', 9, 30)), isNull);
      expect(_problem(_empty, miss(1, 'h', 14, 30)), contains('not on the'));
    });
  });

  group('the minute', () {
    test('typed: 28, 45+2, with a tick or spaces; nonsense is null', () {
      expect(MatchClock.parse('28'), (28, 0));
      expect(MatchClock.parse("45 + 2'"), (45, 2));
      expect(MatchClock.parse('abc'), isNull);
      expect(MatchClock.parse(''), isNull);
      expect(MatchClock.text(45, 2), "45+2'");
    });

    test('1 to 90; added time only after 45 or 90', () {
      expect(_clock.problem(90, 4), isNull);
      expect(_clock.problem(0, 0), contains('1 to 90'));
      expect(_clock.problem(95, 0), contains('1 to 90'));
      expect(_clock.problem(null, 0), isNotNull);
      expect(_clock.problem(60, 2), contains('45 or 90'));
      expect(_clock.problem(45, 21), isNotNull);
    });

    test('U15 plays 2 × 40, U13 2 × 25; extra time goes to 120', () {
      expect(const MatchClock(half: 40).edges, [40, 80]);
      expect(const MatchClock(half: 25).problem(45, 2), contains('25 or 50'));
      const cup = MatchClock(extraTime: true);
      expect(cup.problem(119, 0), isNull);
      expect(cup.problem(121, 0), contains('1 to 120'));
      expect(cup.problem(120, 1), isNull);
    });
  });

  test('score: own goals count for the other side; half-time has 45+2', () {
    final r = _with([
      _goal(1, 'h', 9, 23),
      _goal(2, 'a', 10, 45, plus: 2),
      _goal(3, 'a', 5, 83, kind: GoalKind.own),
    ]);
    expect(r.score(), (2, 1));
    expect(r.score(upTo: 45), (1, 1));
    expect(r.isHomeSide(r.events[2]), isTrue);
    expect(r.stateOf('a', 'a5').goals, 0);
  });

  test('the timeline is in match order, whatever the order written', () {
    final r = _with([
      _goal(1, 'h', 9, 90, plus: 4),
      _goal(2, 'h', 9, 46),
      _goal(3, 'h', 9, 45, plus: 2),
    ]);
    expect([for (final e in r.timeline) e.id], [3, 2, 1]);
  });

  test('second yellow is worked out, and undone with the first', () {
    final r = _with([
      _card(1, 'a', 'a4', 31, why: 'Dissent'),
      _card(2, 'a', 'a4', 71),
    ]);
    expect(r.isSecondYellow(r.events[1]), isTrue);
    expect(r.needsReason(r.events[1]), isFalse);
    expect(r.stateOf('a', 'a4').sentOff?.id, 2);
    final undone = r.withoutEvent(1);
    expect(undone.isSecondYellow(undone.events.single), isFalse);
    expect(undone.needsReason(undone.events.single), isTrue);
    expect(undone.stateOf('a', 'a4').onPitch, isTrue);
  });

  test('a card needs a reason; spaces are not one', () {
    expect(_empty.needsReason(_card(1, 'h', 'h5', 10)), isTrue);
    expect(_empty.needsReason(_card(1, 'h', 'h5', 10, why: '  ')), isTrue);
    expect(
      _empty.needsReason(_card(1, 'h', 'official-1', 10, why: 'Dissent')),
      isFalse,
    );
  });

  group('who was on the pitch', () {
    final r = _with([_sub(1, 'h', 7, 14, 58)]);

    test('starter off, substitute on, unused, sent off', () {
      expect(r.stateOf('h', 'h7').onPitch, isFalse);
      expect(r.stateOf('h', 'h7').wentOff?.minute, 58);
      expect(r.stateOf('h', 'h14').cameOn?.minute, 58);
      expect(r.stateOf('h', 'h15').played, isFalse);
    });

    test('a goal before going off is fine, after it is refused', () {
      expect(_problem(r, _goal(2, 'h', 7, 40)), isNull);
      expect(_problem(r, _goal(2, 'h', 7, 70)), contains('not on the pitch'));
      expect(_problem(r, _goal(2, 'h', 14, 40)), contains('not on the pitch'));
      // In the same minute either order is possible
      expect(_problem(r, _goal(2, 'h', 7, 58)), isNull);
      expect(_problem(r, _goal(2, 'h', 14, 58)), isNull);
    });

    test('the assist too', () {
      expect(
        _problem(r, _goal(2, 'h', 9, 70, assist: 'h7')),
        contains('(assist)'),
      );
      expect(_problem(r, _goal(2, 'h', 9, 70, assist: 'h14')), isNull);
    });

    test('on then off again; nobody comes on twice', () {
      final two = r.withEvent(_sub(2, 'h', 14, 15, 80));
      expect(two.stateOf('h', 'h14').onPitch, isFalse);
      expect(
        _problem(two, _sub(3, 'h', 9, 14, 85)),
        contains('came on already'),
      );
      expect(_problem(two, _sub(3, 'h', 9, 8, 85)), contains('started'));
    });

    test('nothing more for someone sent off', () {
      final red = _with([
        _card(1, 'h', 'h5', 30, c: CardColour.red, why: 'Violent conduct'),
      ]);
      expect(_problem(red, _goal(2, 'h', 5, 40)), contains('not on the pitch'));
      expect(
        _problem(red, _card(2, 'h', 'h5', 40)),
        contains('already sent off'),
      );
      expect(_problem(red, _card(2, 'h', 'h5', 20)), isNull);
    });

    test('removing a substitution shows the later goal as wrong', () {
      final goal = _goal(2, 'h', 14, 70);
      final all = r.withEvent(goal);
      expect(_problem(all, goal, entering: false), isNull);
      expect(_problem(all.withoutEvent(1), goal, entering: false), isNotNull);
    });
  });

  group('substitutions', () {
    final five = [
      for (var i = 0; i < 5; i++) _sub(i + 1, 'h', i + 2, i + 12, 50 + i),
    ];

    test('5, then only a head injury', () {
      final r = _with(five);
      expect(_problem(r, _sub(6, 'h', 9, 17, 80)), contains('All 5'));
      expect(
        _problem(r, _sub(6, 'h', 9, 17, 80, why: ReportReasons.headInjury)),
        isNull,
      );
      // Correcting one of the five is not a sixth
      expect(_problem(r, _sub(5, 'h', 6, 17, 60)), isNull);
    });

    test('one concussion substitute per team; the other gets one extra', () {
      final r = _with([
        ...five,
        _sub(10, 'a', 3, 12, 20, why: ReportReasons.headInjury),
      ]);
      expect((r.subsUsed('a'), r.subsAllowed('a', 5)), (0, 5));
      expect(r.subsAllowed('h', 5), 6);
      // The extra one is for any reason
      expect(_problem(r, _sub(12, 'h', 9, 17, 80)), isNull);
    });

    test('the 2nd head injury counts as normal; still only one extra', () {
      final r = _with([
        _sub(10, 'a', 3, 12, 20, why: ReportReasons.headInjury),
        _sub(11, 'a', 4, 13, 30, why: ReportReasons.headInjury),
      ]);
      expect(r.concussionSub('a')?.id, 10);
      expect(r.subsUsed('a'), 1);
      expect(r.subsAllowed('h', 5), 6);
      // An earlier one entered later becomes the concussion substitute
      final earlier = r.withEvent(
        _sub(12, 'a', 5, 14, 10, why: ReportReasons.headInjury),
      );
      expect(earlier.concussionSub('a')?.id, 12);
      expect(earlier.subsUsed('a'), 2);
    });

    test('none left: a 2nd head injury leaves the team one player short', () {
      final again = _sub(7, 'h', 9, 18, 85, why: ReportReasons.headInjury);
      final r = _with([
        ...five,
        _sub(6, 'h', 8, 17, 80, why: ReportReasons.headInjury),
      ]);
      expect(r.subsUsed('h'), 5);
      expect(_problem(r, again), contains('one player fewer'));
      final all = r.withEvent(again);
      expect(_problem(all, again, entering: false), contains('one player'));
      // Not the fault of the concussion substitute, nor of the five
      for (final e in r.events) {
        expect(_problem(all, e, entering: false), isNull);
      }
      // With the other team's head injury there is one left
      final extra = r.withEvent(
        _sub(20, 'a', 3, 12, 20, why: ReportReasons.headInjury),
      );
      expect(_problem(extra, again), isNull);
    });
  });

  test('a draft comes back the same; a broken event is left out', () {
    final r = _with([
      _goal(1, 'h', 9, 45, plus: 2, assist: 'h8'),
      _card(2, 'a', 'official-1', 60, why: 'Kicked the ball away'),
      _sub(3, 'h', 7, 14, 58, why: 'Injury'),
    ]).copyWith(addedTime: {0: 2}, savedAt: DateTime(2026, 12, 24, 16, 21));
    final map = jsonDecode(jsonEncode(r.toMap())) as Map<String, dynamic>;
    (map['events'] as List).add({'type': 'throw-in'});
    final back = MatchReport.fromMap(map)!;
    expect(back.toMap(), r.toMap());
    expect(back.events, hasLength(3));
    expect(back.squad('h').player('h9')?.number, 9);
    expect(back.addedTime, {0: 2});
  });
}
