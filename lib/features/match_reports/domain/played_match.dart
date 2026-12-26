import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';

/// Who really played (4c2), for the marks on both team sheets. Never saved:
/// it is worked out from the report's events, so it can't disagree with
/// the timeline.
///
/// - As soon as the sheet is saved: the starters have P, as on GEDFA's
///   paper sheet. Nothing more for the clubs until the approval.
/// - While the match is on, for the referee, the 4th official and the
///   commissioner: what the live log has ([report] is the log).
/// - After the FA's approval, for everyone who sees the sheet: the whole
///   report ([isFinal]), with the unused substitutes in grey.
class PlayedMatch {
  const PlayedMatch({
    this.report,
    this.isFinal = false,
    this.approvedAt,
    this.result,
    this.unreadable = false,
  });

  final MatchReport? report;
  final bool isFinal;
  final DateTime? approvedAt;
  final MatchResult? result;

  /// The report is approved but couldn't be read: say so, don't guess.
  final bool unreadable;

  /// What the PDF may say: everything once the report is approved, before
  /// that only P (the S boxes are empty, to tick by hand). The live log is
  /// never printed.
  PlayedMatch get onPaper => isFinal ? this : const PlayedMatch();

  PlayedTeam team(String teamId) => PlayedTeam(this, teamId);

  /// A match nobody kicked off: a team didn't come, or refused to start.
  static bool neverStarted(MatchResult? r) =>
      r != null &&
      (r.ending == 'noShow' || (r.ending == 'walkover' && r.minute == 0));

  /// "Full time 3–1", "Abandoned at 70', 1–0": as it ended on the pitch.
  String get _ended {
    final r = result!;
    final score = scoreText(r.score);
    final at = r.minute == null ? '' : " at ${r.minute}'";
    return switch (r.ending) {
      'abandoned' => 'Abandoned$at, $score',
      'walkover' => 'Walkover$at, $score',
      _ => 'Full time $score',
    };
  }

  /// Over the sheet: "Played · Full time 3–1 · Report approved Sun 20 Dec".
  String? get line => !isFinal || result == null
      ? null
      : [
          'Played',
          _ended,
          'Report approved${approvedAt == null ? '' : ' ${formatShortDate(approvedAt!)}'}',
        ].join(' · ');

  /// The green band of the PDF.
  String? get paperLine => !isFinal || result == null
      ? null
      : 'PLAYED · $_ended · report approved by the FA'
            '${approvedAt == null ? '' : ', ${formatShortDate(approvedAt!)}'}';

  // The same facts = the same object for the screens: the clock ticks
  // every minute, and the PDF is made again only when something changed.
  @override
  bool operator ==(Object other) =>
      other is PlayedMatch &&
      identical(other.report, report) &&
      other.isFinal == isFinal &&
      other.approvedAt == approvedAt &&
      identical(other.result, result) &&
      other.unreadable == unreadable;

  @override
  int get hashCode => Object.hash(report, isFinal, approvedAt, unreadable);
}

/// One team's half of [match].
class PlayedTeam {
  const PlayedTeam(this.match, this.teamId);

  final PlayedMatch match;
  final String teamId;

  /// The key under the sheet explains the arrows once they can be there.
  bool get hasEvents => match.report != null;

  PlayedMark markOf(String playerId, {required bool starter}) {
    final r = match.report;
    if (r == null) return PlayedMark(started: starter);
    final s = r.stateOf(teamId, playerId);
    MatchEvent? yellow;
    var ownGoals = 0;
    for (final e in r.timeline) {
      if (e.teamId != teamId || e.playerId != playerId) continue;
      if (e.isCard && e.card == CardColour.yellow) yellow ??= e;
      if (e.isGoal && e.goal == GoalKind.own) ownGoals++;
    }
    return PlayedMark(
      started: starter,
      on: s.cameOn,
      off: s.wentOff,
      sentOff: s.sentOff,
      yellow: yellow,
      goals: s.goals,
      ownGoals: ownGoals,
    );
  }

  /// Grey: on the sheet and never on the pitch. Only known for sure once
  /// the report is approved.
  bool isUnused(PlayedMark m) => match.isFinal && !m.played;
}

/// What stands beside one player's name.
class PlayedMark {
  const PlayedMark({
    required this.started,
    this.on,
    this.off,
    this.sentOff,
    this.yellow,
    this.goals = 0,
    this.ownGoals = 0,
  });

  final bool started;
  final MatchEvent? on;
  final MatchEvent? off;
  final MatchEvent? sentOff;

  /// The first yellow.
  final MatchEvent? yellow;
  final int goals;
  final int ownGoals;

  bool get played => started || on != null;

  /// "P" in the starting 11, "S" came on, null = not on the pitch (yet).
  String? get tick => started
      ? 'P'
      : on != null
      ? 'S'
      : null;

  bool get isSecondYellow => sentOff?.card == CardColour.yellow;
}
