import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/match_card.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/domain/referee_matches.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';

/// S11d (Isaac, 23 Dec 2026): the referee's Matches dashboard (what the
/// summary card counts, the list and filter dropdowns, the search) and the
/// main referee's line on match cards.
void main() {
  KitChoice kit(Color c) => KitChoice(
    slot: KitSlot.home,
    kit: Kit(primary: c, shorts: Colors.white, socks: c),
    raw: const {},
  );

  // Tue 5 Jan 2027, noon
  final now = DateTime(2027, 1, 5, 12);

  Fixture match(
    String id,
    DateTime kickoff, {
    Competition category = Competition.division,
    String home = 'Royal Unique FC',
    String venue = 'Ojobi Park',
  }) => Fixture(
    id: id,
    season: '2026-27',
    competitionId: '2026-27_${category.name}-league',
    category: category,
    ageGroup: category == Competition.juvenile ? AgeGroup.u15 : null,
    round: 4,
    home: FixtureSide(
      id: id,
      name: home,
      shortName: 'H$id',
      colour: Colors.red,
    ),
    away: const FixtureSide(
      id: 'ojr',
      name: 'Ojobi Rangers',
      shortName: 'OJR',
      colour: Colors.green,
    ),
    kits: MatchKits(
      home: kit(Colors.red),
      away: kit(Colors.green),
      homeGk: kit(Colors.purple),
      awayGk: kit(Colors.orange),
    ),
    kickoffAt: kickoff,
    venue: venue,
    status: FixtureStatus.scheduled,
  );

  const me = AppointedOfficial(uid: 'r1', name: 'Kwame Addo');
  const other = AppointedOfficial(uid: 'r2', name: 'Esi Mensah');
  Appointment a(Fixture f, OfficialPlace place, {bool otherRef = false}) => (
    match: f,
    place: place,
    officials: MatchOfficials(
      fixtureId: f.id,
      places: {
        place: me,
        if (otherRef && place != OfficialPlace.referee)
          OfficialPlace.referee: other,
      },
    ),
  );

  final sat = a(match('m4', DateTime(2027, 1, 9, 15)), OfficialPlace.referee);
  final sun = a(
    match(
      'j2',
      DateTime(2027, 1, 10, 9),
      category: Competition.juvenile,
      venue: 'Apam Park',
    ),
    OfficialPlace.assistant1,
    otherRef: true,
  );
  final later = a(
    match('m5', DateTime(2027, 1, 16, 15), home: 'Mumford Eagles'),
    OfficialPlace.fourth,
  );
  final mon = a(
    match('m3', DateTime(2027, 1, 4, 15)),
    OfficialPlace.commissioner,
  );
  final old = a(match('m1', DateTime(2026, 12, 13, 15)), OfficialPlace.referee);
  final matches = RefereeMatches(
    upcoming: [sat, sun, later],
    played: [mon, old],
  );

  test('the summary card: next, this week (Mon to Sun), done', () {
    expect(matches.next, sat);
    // Mon 4 (played), Sat 9 and Sun 10; not Sat 16 nor 13 Dec
    expect(matches.thisWeek(now), 3);
    expect(matches.played.length, 2);
  });

  test('the list dropdown and its counts', () {
    expect(matches.count(RefereeList.coming), 3);
    expect(matches.count(RefereeList.played), 2);
    expect(matches.count(RefereeList.all), 5);
    expect(matches.shown(RefereeList.played, const RefereeFilter()), [
      mon,
      old,
    ]);
    expect(RefereeList.all.short, 'All');
  });

  test('the filter: only what I have, both assistants as one', () {
    expect(matches.competitions, [Competition.division, Competition.juvenile]);
    expect(matches.places, [
      PlaceChoice.referee,
      PlaceChoice.assistant,
      PlaceChoice.fourth,
      PlaceChoice.commissioner,
    ]);
    expect(PlaceChoice.of(OfficialPlace.assistant2), PlaceChoice.assistant);
    const juv = RefereeFilter(competition: Competition.juvenile);
    expect(matches.shown(RefereeList.all, juv), [sun]);
    final refs = const RefereeFilter().withPlace(PlaceChoice.referee);
    expect(matches.shown(RefereeList.all, refs), [sat, old]);
    expect(const RefereeFilter().label, 'Any match');
    expect(juv.withPlace(PlaceChoice.referee).label, 'Juvenile · Referee');
    expect(juv.withCompetition(null).isSet, isFalse);
  });

  test('the search: a team, a short name or the ground', () {
    expect(
      matches.shown(RefereeList.coming, const RefereeFilter(), 'mumford'),
      [later],
    );
    expect(matches.shown(RefereeList.all, const RefereeFilter(), 'apam'), [
      sun,
    ]);
    expect(matches.shown(RefereeList.all, const RefereeFilter(), 'xyz'), []);
  });

  test("the calendar's marks and the other referee's name", () {
    expect(placeMark(OfficialPlace.referee), 'R');
    expect(placeMark(OfficialPlace.assistant2), 'A2');
    expect(placeMark(OfficialPlace.fourth), '4th');
    expect(placeMark(OfficialPlace.commissioner), 'C');
    expect(otherReferee(sun, 'r1'), 'Esi Mensah');
    expect(otherReferee(sat, 'r1'), isNull); // I am the referee
    expect(otherReferee(later, 'r1'), isNull); // none appointed
  });

  for (final b in Brightness.values) {
    testWidgets('the referee line on a match card, ${b.name}', (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: b == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
          home: Scaffold(
            body: ListView(
              children: [
                // The FA's card works it out from the officials
                MatchCard(fixture: sat.match, officials: sat.officials),
                MatchCard(fixture: later.match, officials: null),
                // A club's card more than 24 h before
                MatchCard(
                  fixture: later.match,
                  showOfficials: false,
                  refereeLine: const RefereeLine.later(),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Referee Kwame Addo', findRichText: true), findsOne);
      expect(find.text('No referee yet'), findsOneWidget);
      expect(find.text('Referee named the day before'), findsOneWidget);
      expect(find.text('Officials set'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
