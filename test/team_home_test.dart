import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/suspensions/domain/player_suspension.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';

/// The team's Home (TDa): which matches show, "in 4 days", Needs you.

KitChoice _kit(KitSlot slot) => KitChoice(
  slot: slot,
  kit: const Kit(primary: Colors.red, shorts: Colors.white, socks: Colors.red),
  raw: const {},
);

const _us = FixtureSide(
  id: 'ruf',
  name: 'Royal Unique FC',
  shortName: 'RUF',
  colour: Colors.red,
);
const _them = FixtureSide(
  id: 'ast',
  name: 'Asebu Stars',
  shortName: 'AST',
  colour: Colors.green,
);

Fixture _match(
  String id,
  DateTime? kickoff, {
  Competition category = Competition.division,
  AgeGroup? ageGroup,
  FixtureStatus status = FixtureStatus.scheduled,
  MatchResult? result,
}) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: '2026-27_${category.name}-league',
  category: category,
  ageGroup: ageGroup,
  round: 1,
  home: _us,
  away: _them,
  kits: MatchKits(
    home: _kit(KitSlot.home),
    away: _kit(KitSlot.away),
    homeGk: _kit(KitSlot.goalkeeper),
    awayGk: _kit(KitSlot.goalkeeper),
  ),
  kickoffAt: kickoff,
  venue: 'Apam Park',
  status: status,
  result: result,
);

var _n = 0;
Player _player({
  Competition category = Competition.division,
  AgeGroup? ageGroup,
  ApprovalStatus status = ApprovalStatus.approved,
  bool notEligible = false,
}) => Player(
  id: 'p${_n++}',
  teamId: 'ruf',
  teamName: 'Royal Unique FC',
  category: category,
  fullName: 'Player $_n',
  dob: DateTime(2000),
  position: Position.gk,
  jerseyNo: _n % 99 + 1,
  status: status,
  ageGroup: ageGroup,
  notEligible: notEligible,
);

List<TeamNeed> _needs({
  Set<Competition> categories = const {Competition.division},
  List<Player> players = const [],
  bool correctionAsked = false,
  bool screeningPlanned = false,
  int feeLeft = 0,
  bool feeStarted = true,
}) => teamNeeds(
  categories: categories,
  players: players,
  juvenileGroups: AgeGroup.values,
  correctionAsked: correctionAsked,
  screeningPlanned: screeningPlanned,
  feeLeft: feeLeft,
  feeStarted: feeStarted,
  matchdaySquad: 18,
  minPlayers: 7,
);

void main() {
  // Tue 10 Nov 2026, 9 pm
  final now = DateTime(2026, 11, 10, 21);

  group('countdownLabel counts calendar days', () {
    test('Saturday seen on Tuesday night is in 4 days', () {
      expect(countdownLabel(DateTime(2026, 11, 14, 15), now), 'in 4 days');
    });
    test('today, tomorrow and on now', () {
      expect(countdownLabel(DateTime(2026, 11, 10, 22), now), 'Today');
      expect(countdownLabel(DateTime(2026, 11, 11, 9), now), 'Tomorrow');
      expect(countdownLabel(DateTime(2026, 11, 10, 20), now), 'On now');
    });
  });

  group('A page for each side (HT4)', () {
    Fixture juvenile(String id, DateTime at, AgeGroup g) =>
        _match(id, at, category: Competition.juvenile, ageGroup: g);
    final all = [
      _match('played', DateTime(2026, 11, 7, 15)),
      _match('div2', DateTime(2026, 11, 21, 15)),
      _match('div1', DateTime(2026, 11, 14, 15)),
      juvenile('u15', DateTime(2026, 11, 11, 15), AgeGroup.u15),
      juvenile('u15b', DateTime(2026, 11, 18, 15), AgeGroup.u15),
      _match('off', DateTime(2026, 11, 12), status: FixtureStatus.cancelled),
      _match('later', null, status: FixtureStatus.postponed),
    ];

    test('the next match of each side, the soonest first', () {
      expect(nextOfEachSide(all, now).map((f) => f.id), ['u15', 'div1']);
    });

    test('a match still on (under 2 hours) stays the next one', () {
      final on = _match('on', DateTime(2026, 11, 10, 20));
      expect(nextOfEachSide([...all, on], now).first.id, 'on');
    });

    test('sidesOf: the Division, then only the age groups the club has', () {
      expect(
        sidesOf(
          {Competition.division, Competition.juvenile},
          const [AgeGroup.u15, AgeGroup.u17],
        ).map((s) => s.label),
        ['Division', 'U15', 'U17'],
      );
      expect(sidesOf({Competition.division}, AgeGroup.values).length, 1);
    });
  });

  group('Match day (HT4)', () {
    final morning = _match('u15', DateTime(2026, 11, 14, 10));
    final afternoon = _match('div', DateTime(2026, 11, 14, 15));
    final both = [afternoon, morning];
    DateTime at(int h, [int m = 0]) => DateTime(2026, 11, 14, h, m);

    test('only today, until midnight; the played ones go last', () {
      expect(matchesToday(both, now), isEmpty);
      expect(matchesToday(both, at(0, 1)).map((f) => f.id), ['u15', 'div']);
      expect(matchesToday(both, at(13)).map((f) => f.id), ['div', 'u15']);
      expect(matchesToday(both, at(23, 59)).length, 2);
      expect(matchesToday(both, DateTime(2026, 11, 15)), isEmpty);
    });

    test('counts to the first lock still open, then the first kick-off', () {
      ({String id, bool toLock})? board(DateTime t) {
        final c = countdownOf(matchesToday(both, t), t);
        return c == null ? null : (id: c.match.id, toLock: c.toLock);
      }

      expect(board(at(8)), (id: 'u15', toLock: true));
      // The U15 sheet is locked: now the Division one matters
      expect(board(at(9, 30)), (id: 'div', toLock: true));
      expect(board(at(14)), (id: 'div', toLock: false));
      expect(board(at(15)), isNull);
    });
  });

  test('Recent results: newest first, by side, five at most, only a score '
      'that counts', () {
    Fixture result(int day, {AgeGroup? group, String ending = 'fullTime'}) =>
        _match(
          'm$day',
          DateTime(2026, 10, day, 15),
          category: group == null ? Competition.division : Competition.juvenile,
          ageGroup: group,
          result: MatchResult(score: (home: 1, away: 0), ending: ending),
        );
    final all = [
      for (var d = 1; d <= 6; d++) result(d),
      result(7, group: AgeGroup.u15),
      result(8, ending: 'abandoned'),
      _match('none', DateTime(2026, 10, 9, 15)),
    ];
    List<String> ids(TeamSide? side) => [
      for (final f in lastResults(all, side: side)) f.id,
    ];
    expect(ids(null), ['m7', 'm6', 'm5', 'm4', 'm3']);
    expect(ids(const TeamSide.division()), ['m6', 'm5', 'm4', 'm3', 'm2']);
    expect(ids(const TeamSide.juvenile(AgeGroup.u15)), ['m7']);
    expect(ids(const TeamSide.juvenile(AgeGroup.u17)), isEmpty);
  });

  test('when a sheet is due, and "Can play on …"', () {
    expect(dueWords(DateTime(2026, 11, 10, 22), now), '10:00 pm');
    expect(dueWords(DateTime(2026, 11, 11, 14), now), 'tomorrow, 2:00 pm');
    expect(dueWords(DateTime(2026, 11, 14, 14), now), 'Sat, 2:00 pm');
    // The same weekday next week needs its date
    expect(dueWords(DateTime(2026, 11, 17, 14), now), 'Tue 17 Nov, 2:00 pm');
    expect(canPlayLabel(null, now), 'Can play');
    expect(canPlayLabel(DateTime(2026, 11, 10, 22), now), 'Can play today');
    expect(
      canPlayLabel(DateTime(2026, 11, 14, 15), now),
      'Can play on Saturday',
    );
    expect(
      canPlayLabel(DateTime(2026, 11, 17, 15), now),
      'Can play on Tue 17 Nov',
    );
  });

  test('SideSquad: approved players of the side, less the suspended, the '
      'injured and the unavailable', () {
    final injured = _player();
    final banned = _player();
    final waiting = _player(status: ApprovalStatus.pending);
    final child = _player(
      category: Competition.juvenile,
      ageGroup: AgeGroup.u15,
    );
    final squad = SideSquad.of(
      const TeamSide.division(),
      [injured, banned, _player(), waiting, child],
      {
        banned.id: BanStatus(
          suspension: PlayerSuspension(
            id: 's',
            playerId: banned.id,
            playerName: banned.fullName,
            teamId: 'ruf',
            teamName: 'Royal Unique FC',
            season: '2026-27',
            competition: const TeamSide.division(),
            reason: BanReason.redCard,
            matches: 1,
            fixtureIds: const [],
          ),
          left: 1,
          toMiss: const [],
          notInCalendar: 1,
        ),
      },
      {
        for (final p in [injured, waiting, child])
          p.id: PlayerProfile(
            playerId: p.id,
            teamId: 'ruf',
            availability: Availability.injured,
          ),
      },
    );
    expect(squad.approved, 3);
    expect(squad.canPlay, 1);
    // The suspended first; a player waiting for the FA isn't counted
    expect(squad.out.map((o) => o.player.id), [banned.id, injured.id]);
    expect(squad.out.first.reason, 'Suspended: red card, 1 match left');
    expect(squad.out.last.reason, 'Marked injured in Profiles');
  });

  group('MatchView: the Division | Juvenile switch', () {
    final both = {Competition.division, Competition.juvenile};
    final all = [
      _match('div', DateTime(2026, 11, 14)),
      _match(
        'u15',
        DateTime(2026, 11, 11),
        category: Competition.juvenile,
        ageGroup: AgeGroup.u15,
      ),
      _match(
        'u17',
        DateTime(2026, 11, 18),
        category: Competition.juvenile,
        ageGroup: AgeGroup.u17,
      ),
    ];

    test('not chosen yet: the first competition (Division)', () {
      expect(const MatchView().filter(all, both).map((f) => f.id), ['div']);
    });

    test('Juvenile, all age groups, or one', () {
      const juvenile = MatchView(competition: Competition.juvenile);
      expect(juvenile.filter(all, both).map((f) => f.id), ['u15', 'u17']);
      const u17 = MatchView(
        competition: Competition.juvenile,
        ageGroup: AgeGroup.u17,
      );
      expect(u17.filter(all, both).map((f) => f.id), ['u17']);
    });

    test('a club only in Juvenile ignores a saved Division choice', () {
      const saved = MatchView(competition: Competition.division);
      expect(saved.shownFor({Competition.juvenile}), Competition.juvenile);
    });
  });

  group('teamNeeds', () {
    List<Player> approved(int n) => [for (var i = 0; i < n; i++) _player()];

    test('a full squad, nothing owed: all caught up', () {
      expect(_needs(players: approved(18)), isEmpty);
    });

    test('16 approved: can play, 2 more for a full squad (not red)', () {
      final need = _needs(players: approved(16)).single;
      expect(need.kind, TeamNeedKind.squadShort);
      expect(need.readiness!.canPlay, isTrue);
      expect(need.readiness!.missing, 2);
      expect(need.urgent, isFalse);
    });

    test("6 approved: can't play yet (red), 1 more to play", () {
      final need = _needs(players: approved(6)).single;
      expect(need.readiness!.canPlay, isFalse);
      expect(need.readiness!.missingToPlay, 1);
      expect(need.urgent, isTrue);
    });

    test('7 approved is enough to play', () {
      expect(_needs(players: approved(7)).single.readiness!.canPlay, isTrue);
    });

    test(
      'players sent back come first; not eligible children are left out',
      () {
        final needs = _needs(
          categories: {Competition.division, Competition.juvenile},
          players: [
            ...approved(18),
            for (final g in AgeGroup.values)
              for (var i = 0; i < 18; i++)
                _player(category: Competition.juvenile, ageGroup: g),
            _player(status: ApprovalStatus.rejected),
            _player(
              category: Competition.juvenile,
              ageGroup: AgeGroup.u13,
              status: ApprovalStatus.rejected,
              notEligible: true,
            ),
          ],
        );
        expect(needs.single.kind, TeamNeedKind.playersSentBack);
        expect(needs.single.count, 1);
      },
    );

    test(
      'in the mockup order: sent back, correction, screening, fee, squad',
      () {
        final needs = _needs(
          players: [
            ...approved(16),
            _player(status: ApprovalStatus.rejected),
            _player(
              category: Competition.juvenile,
              ageGroup: AgeGroup.u15,
              status: ApprovalStatus.pending,
            ),
          ],
          correctionAsked: true,
          screeningPlanned: true,
          feeLeft: 200,
        );
        expect(needs.map((n) => n.kind), [
          TeamNeedKind.playersSentBack,
          TeamNeedKind.correctionAsked,
          TeamNeedKind.screening,
          TeamNeedKind.feeOwed,
          TeamNeedKind.squadShort,
        ]);
      },
    );

    test('no screening day planned: waiting children are not a to-do', () {
      final needs = _needs(
        players: [
          ...approved(18),
          _player(
            category: Competition.juvenile,
            ageGroup: AgeGroup.u15,
            status: ApprovalStatus.pending,
          ),
        ],
      );
      expect(needs, isEmpty);
    });

    test('nothing paid yet is red; part paid is not', () {
      expect(
        _needs(
          players: approved(18),
          feeLeft: 500,
          feeStarted: false,
        ).single.urgent,
        isTrue,
      );
      expect(
        _needs(players: approved(18), feeLeft: 200).single.urgent,
        isFalse,
      );
    });

    test('juvenile: one squad row per age group short of 18', () {
      final needs = _needs(
        categories: {Competition.juvenile},
        players: [
          for (var i = 0; i < 18; i++)
            _player(category: Competition.juvenile, ageGroup: AgeGroup.u13),
          for (var i = 0; i < 9; i++)
            _player(category: Competition.juvenile, ageGroup: AgeGroup.u15),
        ],
      );
      expect(needs.map((n) => n.ageGroup), [AgeGroup.u15, AgeGroup.u17]);
      expect(needs.first.urgent, isFalse);
      expect(needs.last.urgent, isTrue);
    });
  });

  test('Squad tiles: the Division by status, juvenile by age group', () {
    final glance = SquadGlance.of([
      _player(),
      _player(),
      _player(status: ApprovalStatus.pending),
      _player(status: ApprovalStatus.rejected),
      _player(category: Competition.juvenile, ageGroup: AgeGroup.u15),
    ]);
    expect(glance.division, 4);
    expect(glance.divisionApproved, 2);
    expect(glance.divisionWaiting, 1);
    expect(glance.divisionSentBack, 1);
    expect(glance.juvenileByGroup[AgeGroup.u15], 1);
    expect(glance.juvenile, 1);
  });
}
