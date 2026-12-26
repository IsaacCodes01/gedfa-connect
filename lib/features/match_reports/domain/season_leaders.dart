import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// Who leads one line of Season stats. [others]: how many share the place.
typedef Leader = ({String name, int count, int others});

/// The five lines on the FA's Home (HT6): the Division, only from reports
/// the FA approved, as played on the pitch (not an awarded score).
class SeasonLeaders {
  const SeasonLeaders({
    this.scorer,
    this.assists,
    this.cleanSheets,
    this.attack,
    this.defence,
  });

  final Leader? scorer;
  final Leader? assists;

  /// Teams: matches without conceding, goals scored, fewest let in.
  final Leader? cleanSheets;
  final Leader? attack;
  final Leader? defence;

  factory SeasonLeaders.of(
    Iterable<Fixture> matches,
    Iterable<MatchReport> approved,
  ) {
    final goals = <String, int>{}, assists = <String, int>{};
    final names = <String, String>{};
    final ids = {for (final f in matches) f.id};
    for (final r in approved) {
      if (!ids.contains(r.fixtureId)) continue;
      void add(Map<String, int> to, String teamId, String playerId) {
        to.update(playerId, (n) => n + 1, ifAbsent: () => 1);
        final name = r.squad(teamId).player(playerId)?.name;
        if (name != null) names[playerId] = shortName(name);
      }

      for (final e in r.events) {
        if (!e.isGoal || e.goal == GoalKind.own) continue;
        add(goals, e.teamId, e.playerId);
        if (e.assistId case final id?) add(assists, e.teamId, id);
      }
    }

    final clean = <String, int>{}, scored = <String, int>{};
    final letIn = <String, int>{}, teams = <String, String>{};
    for (final f in matches) {
      final result = f.result;
      if (result == null || !result.isApproved || !result.isFinished) continue;
      final s = result.score;
      for (final (side, own, theirs) in [
        (f.home, s.home, s.away),
        (f.away, s.away, s.home),
      ]) {
        teams[side.id] = side.shortName;
        scored.update(side.id, (n) => n + own, ifAbsent: () => own);
        letIn.update(side.id, (n) => n + theirs, ifAbsent: () => theirs);
        if (theirs == 0) clean.update(side.id, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return SeasonLeaders(
      scorer: _lead(goals, names),
      assists: _lead(assists, names),
      cleanSheets: _lead(clean, teams),
      attack: _lead(scored, teams),
      defence: _lead(letIn, teams, fewest: true),
    );
  }

  static Leader? _lead(
    Map<String, int> counts,
    Map<String, String> names, {
    bool fewest = false,
  }) {
    if (counts.isEmpty) return null;
    final best = counts.values.reduce(
      (a, b) => (fewest ? a < b : a > b) ? a : b,
    );
    if (!fewest && best == 0) return null;
    final first = [
      for (final e in counts.entries)
        if (e.value == best) names[e.key] ?? 'Unknown',
    ]..sort();
    return (name: first.first, count: best, others: first.length - 1);
  }
}
