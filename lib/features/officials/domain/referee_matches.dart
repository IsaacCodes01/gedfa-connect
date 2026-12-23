import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

// S11d (Isaac, 23 Dec 2026, mockup S11d in modern-tabs.html): the referee's
// Matches tab as a dashboard. Pure: what the summary card says, the two
// dropdowns (which list, which filter) and the search, from the referee's
// appointments. Like the coach's clipboard: the same matches, sorted the
// way the referee asks.

/// The first dropdown: which of my matches to show.
enum RefereeList {
  coming('Coming up', 'Coming up', 'Soonest first'),
  played('Played', 'Played', 'Newest first'),
  all('All my matches', 'All', 'The whole season');

  const RefereeList(this.label, this.short, this.line);

  /// In the menu.
  final String label;

  /// On the pill (it is narrow).
  final String short;

  /// The grey line under [label] in the menu.
  final String line;
}

/// "My place" in the filter: both assistants are one choice.
enum PlaceChoice {
  referee('Referee'),
  assistant('Assistant'),
  fourth('4th official'),
  commissioner('Commissioner');

  const PlaceChoice(this.label);

  final String label;

  static PlaceChoice of(OfficialPlace place) => switch (place) {
    OfficialPlace.referee => referee,
    OfficialPlace.assistant1 || OfficialPlace.assistant2 => assistant,
    OfficialPlace.fourth => fourth,
    OfficialPlace.commissioner => commissioner,
  };
}

/// The second dropdown: a competition and / or a place; null = any.
class RefereeFilter {
  const RefereeFilter({this.competition, this.place});

  final Competition? competition;
  final PlaceChoice? place;

  bool get isSet => competition != null || place != null;

  RefereeFilter withCompetition(Competition? c) =>
      RefereeFilter(competition: c, place: place);

  RefereeFilter withPlace(PlaceChoice? p) =>
      RefereeFilter(competition: competition, place: p);

  /// "Juvenile · Referee", or "Any match".
  String get label {
    final words = [?competition?.label, ?place?.label];
    return words.isEmpty ? 'Any match' : words.join(' · ');
  }

  bool keeps(Appointment a) =>
      (competition == null || a.match.category == competition) &&
      (place == null || PlaceChoice.of(a.place) == place);
}

/// The calendar's mark for my place: "R", "A1", "A2", "4th", "C".
String placeMark(OfficialPlace place) => switch (place) {
  OfficialPlace.referee => 'R',
  OfficialPlace.commissioner => 'C',
  _ => place.short,
};

/// Everything the Matches tab shows, from my appointments ([upcoming] in
/// kick-off order, [played] newest first, as [appointmentsOf] gives them).
class RefereeMatches {
  const RefereeMatches({required this.upcoming, required this.played});

  final List<Appointment> upcoming;
  final List<Appointment> played;

  bool get isEmpty => upcoming.isEmpty && played.isEmpty;

  /// The competitions I have matches in (the filter shows Competition only
  /// when there are two).
  List<Competition> get competitions => [
    for (final c in Competition.values)
      if ([...upcoming, ...played].any((a) => a.match.category == c)) c,
  ];

  /// The places I was given, in the usual order.
  List<PlaceChoice> get places => [
    for (final p in PlaceChoice.values)
      if ([...upcoming, ...played].any((a) => PlaceChoice.of(a.place) == p)) p,
  ];

  /// My next match (the summary card), or null.
  Appointment? get next => upcoming.firstOrNull;

  /// Matches from Monday to Sunday of [now]'s week, played or not.
  int thisWeek(DateTime now) {
    final local = now.toLocal();
    final monday = DateTime(
      local.year,
      local.month,
      local.day - (local.weekday - 1),
    );
    final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
    return [
      for (final a in [...upcoming, ...played])
        if (a.match.kickoffAt?.toLocal() case final k?
            when !k.isBefore(monday) && k.isBefore(nextMonday))
          a,
    ].length;
  }

  /// How many in [list] (before the filter and the search).
  int count(RefereeList list) => switch (list) {
    RefereeList.coming => upcoming.length,
    RefereeList.played => played.length,
    RefereeList.all => upcoming.length + played.length,
  };

  /// What the list shows: [list], then the [filter], then the [query]
  /// (a team's name or short name, or the ground).
  List<Appointment> shown(
    RefereeList list,
    RefereeFilter filter, [
    String query = '',
  ]) {
    final q = query.trim().toLowerCase();
    bool found(Appointment a) {
      if (q.isEmpty) return true;
      final f = a.match;
      return [
        f.home.name,
        f.away.name,
        f.home.shortName,
        f.away.shortName,
        f.venue,
      ].any((t) => t.toLowerCase().contains(q));
    }

    return [
      for (final a in switch (list) {
        RefereeList.coming => upcoming,
        RefereeList.played => played,
        RefereeList.all => [...upcoming, ...played],
      })
        if (filter.keeps(a) && found(a)) a,
    ];
  }
}

/// The main referee of [a]'s match when it isn't me ([uid]): the name for
/// the card's line, or null.
String? otherReferee(Appointment a, String uid) {
  final ref = a.officials[OfficialPlace.referee];
  return ref == null || ref.uid == uid ? null : ref.name;
}
