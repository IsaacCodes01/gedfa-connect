import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';

/// `matchStats/{fixtureId}` (Season Stats 2, D): the short copy of an
/// approved report that everybody with a role may read. The report is the
/// chef's notebook; this is the menu on the wall.
///
/// **Never in it:** why a player went off (an injury), the referee,
/// incidents, notes, the sheet's photo, a coach's name. A card's reason
/// typed by hand becomes "Other".
Map<String, dynamic> matchStatsMap(MatchReport r) => {
  'fixtureId': r.fixtureId,
  'teamIds': [r.homeId, r.awayId],
  'events': [for (final e in r.timeline) _event(e)],
  'addedTime': {for (final e in r.addedTime.entries) '${e.key}': e.value},
  'squads': {
    for (final e in r.squads.entries)
      e.key: {
        'players': [for (final p in e.value.players) p.toMap()],
        // Only the IDs: a coach's card counts for the team, not a player
        'officials': [
          for (final o in e.value.officials) {'id': o.id},
        ],
      },
  },
  'end': {'ending': r.end.ending.name, 'minute': ?r.end.minute},
};

/// Written out field by field: something new in a report stays private
/// until somebody adds it here.
Map<String, dynamic> _event(MatchEvent e) => {
  'id': e.id,
  'type': e.type.name,
  'teamId': e.teamId,
  'playerId': e.playerId,
  'minute': e.minute,
  if (e.added > 0) 'added': e.added,
  if (e.isGoal) 'goal': e.goal.name,
  'assistId': ?e.assistId,
  if (e.isCard) 'card': e.card.name,
  if (e.isCard) 'reason': ?_reason(e.reason),
  'onId': ?e.onId,
};

String? _reason(String? words) => words == null || words.trim().isEmpty
    ? null
    : ReportReasons.known.contains(words)
    ? words
    : ReportReasons.other;

/// Read back as a report without its private parts, so Season stats counts
/// it like any other.
MatchReport? matchStatsFrom(Map<String, dynamic> m) {
  final teams = m['teamIds'];
  if (teams is! List || teams.length != 2) return null;
  return MatchReport.fromMap({...m, 'homeId': teams[0], 'awayId': teams[1]});
}
