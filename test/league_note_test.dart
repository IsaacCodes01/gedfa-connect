import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/league_note.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/notifications/presentation/widgets/note_look.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';

/// MT-h: the rest of the league hears of a postponed / cancelled match.

KitChoice _kit(KitSlot slot) => KitChoice(
  slot: slot,
  kit: const Kit(primary: Colors.red, shorts: Colors.white, socks: Colors.red),
  raw: const {},
);

FixtureSide _side(String id, String name) =>
    FixtureSide(id: id, name: name, shortName: id, colour: Colors.blue);

Fixture _match(
  String id,
  FixtureSide home,
  FixtureSide away, {
  String competitionId = '2026-27_division-league',
  AgeGroup? ageGroup,
}) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: competitionId,
  category: ageGroup == null ? Competition.division : Competition.juvenile,
  ageGroup: ageGroup,
  round: 4,
  home: home,
  away: away,
  kits: MatchKits(
    home: _kit(KitSlot.home),
    away: _kit(KitSlot.away),
    homeGk: _kit(KitSlot.goalkeeper),
    awayGk: _kit(KitSlot.goalkeeper),
  ),
  kickoffAt: DateTime(2026, 11, 14, 15),
  venue: 'Apam Park',
  status: FixtureStatus.postponed,
);

void main() {
  final apam = _side('apam', 'Apam Youth');
  final royal = _side('ruf', 'Royal Unique FC');
  final stars = _side('ast', 'Asebu Stars');
  final ojobi = _side('ojr', 'Ojobi Rangers');
  final match = _match('m1', apam, royal);

  test('the line names the matchday, both teams and the reason', () {
    expect(
      LeagueNote.line(match, cancelled: false, reason: 'Waterlogged pitch.'),
      'Matchday 4: Apam Youth v Royal Unique FC is postponed, new date to '
      'come. Reason: Waterlogged pitch.',
    );
    expect(
      LeagueNote.line(
        match,
        cancelled: false,
        reason: 'Funeral',
        newKickoff: DateTime(2026, 11, 21, 15),
      ),
      'Matchday 4: Apam Youth v Royal Unique FC is postponed, now '
      'Sat 21 Nov, 3:00 pm. Reason: Funeral.',
    );
    expect(
      LeagueNote.line(match, cancelled: true, reason: 'Club withdrew'),
      'Matchday 4: Apam Youth v Royal Unique FC is cancelled. '
      'Reason: Club withdrew.',
    );
    final u15 = _match(
      'j1',
      apam,
      royal,
      competitionId: '2026-27_juvenile-league',
      ageGroup: AgeGroup.u15,
    );
    expect(
      LeagueNote.line(u15, cancelled: true, reason: 'Rain'),
      startsWith('U15 · Matchday 4: '),
    );
  });

  test(
    'every other team of the same league, each once; not the two playing',
    () {
      final others = LeagueNote.othersOf(match, [
        match,
        _match('m2', stars, ojobi),
        _match('m3', royal, stars),
        // Another league: not told
        _match(
          'j1',
          _side('juv', 'Juvenile Club B'),
          apam,
          competitionId: '2026-27_juvenile-league',
        ),
      ]);
      expect(others.keys, unorderedEquals(['ast', 'ojr']));
      expect(others['ojr']!.name, 'Ojobi Rangers');
    },
  );

  test('only league matches (a cup tells its teams with the draw)', () {
    expect(LeagueNote.appliesTo(match), isTrue);
    expect(
      LeagueNote.appliesTo(
        _match('c1', apam, royal, competitionId: '2026-27_cup_abc'),
      ),
      isFalse,
    );
  });

  test('the note: title, text, and one match opens it', () {
    final line = LeagueNote.line(match, cancelled: false, reason: 'Rain');
    final one = AppNotification(
      id: 'n',
      audience: 'team:ast',
      kind: NotificationKind.leaguePostponed,
      teamId: 'ast',
      teamName: 'Asebu Stars',
      names: [line],
      count: 1,
      targetId: 'm1',
    );
    expect(one.title, 'A league match was postponed');
    expect(one.body, line);
    expect(one.sender, 'GEDFA');
    final target = noteTarget(one);
    expect(target.target, Routes.teamMatch('m1'));
    expect(target.button, 'Open the match');

    final two = AppNotification(
      id: 'n',
      audience: 'team:ast',
      kind: NotificationKind.leagueCancelled,
      teamId: 'ast',
      teamName: 'Asebu Stars',
      names: [line, 'Matchday 5: …'],
      count: 2,
      targetId: 'm2',
    );
    expect(two.title, '2 league matches cancelled');
    expect(two.listsNames, isTrue);
    expect(noteTarget(two).target, Routes.teamFixtures);
    // Their own icons (unique, see player_suspension_test)
    expect(
      noteKindIcon(NotificationKind.leaguePostponed),
      isNot(noteKindIcon(NotificationKind.fixturePostponed)),
    );
  });
}
