import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';

/// One player's season on their profile: counted from the approved
/// reports, the league and the cups together. A juvenile who also plays in
/// the Division has both here.
class PlayerSeason {
  const PlayerSeason({
    this.apps = 0,
    this.goals = 0,
    this.assists = 0,
    this.yellow = 0,
    this.red = 0,
  });

  factory PlayerSeason.of(String playerId, Iterable<MatchReport> approved) {
    var apps = 0, goals = 0, assists = 0, yellow = 0, red = 0;
    for (final r in approved) {
      if (!r.end.kickedOff) continue;
      for (final teamId in [r.homeId, r.awayId]) {
        final player = r.squad(teamId).player(playerId);
        if (player == null) continue;
        // On the pitch: from the start, or as a substitute. Not the bench.
        if (player.starter || r.stateOf(teamId, playerId).cameOn != null) {
          apps++;
        }
        for (final e in r.events) {
          if (e.teamId != teamId) continue;
          if (e.isGoal && e.assistId == playerId) assists++;
          if (e.playerId != playerId) continue;
          // An own goal is nobody's goal
          if (e.isGoal && e.goal != GoalKind.own) goals++;
          // As in Season stats: a second yellow counts as the red
          if (e.isCard) {
            e.card == CardColour.red || r.isSecondYellow(e) ? red++ : yellow++;
          }
        }
      }
    }
    return PlayerSeason(
      apps: apps,
      goals: goals,
      assists: assists,
      yellow: yellow,
      red: red,
    );
  }

  final int apps;
  final int goals;
  final int assists;
  final int yellow;
  final int red;

  bool get isEmpty => apps + goals + assists + yellow + red == 0;
}
