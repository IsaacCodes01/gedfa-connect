import 'package:cloud_firestore/cloud_firestore.dart';

/// A match's score: home goals, away goals.
typedef MatchScore = ({int home, int away});

MatchScore? _score(Object? m) => switch (m) {
  {'home': final int home, 'away': final int away} => (home: home, away: away),
  _ => null,
};

Map<String, dynamic> scoreMap(MatchScore s) => {'home': s.home, 'away': s.away};

/// "2–1"
String scoreText(MatchScore s) => '${s.home}–${s.away}';

/// A result the FA gave (an upheld protest, a match that didn't finish).
class AwardedResult {
  const AwardedResult({required this.score, required this.reason, this.at});

  final MatchScore score;

  /// "Art. 33"
  final String reason;
  final DateTime? at;
}

/// `fixtures/{id}.result` (Isaac, 25 Dec 2026, as the GFA does it): the
/// score is there as soon as the referee sends the report, for everyone
/// who sees the match. The FA checks the details, not the score. Nothing
/// is here while the match is being played.
class MatchResult {
  const MatchResult({
    required this.score,
    this.isApproved = false,
    this.ending = 'fullTime',
    this.minute,
    this.penalties,
    this.sent,
    this.awarded,
  });

  /// What was played, with the FA's correction in it.
  final MatchScore score;

  /// The FA approved the report: the details are open to the two clubs.
  final bool isApproved;

  /// `MatchEnding`'s name (Phase 4's report).
  final String ending;
  final int? minute;
  final MatchScore? penalties;

  /// The referee's score, when the FA's correction changed it.
  final MatchScore? sent;
  final AwardedResult? awarded;

  bool get isFinished => ending == 'fullTime';
  bool get isScoreCorrected => sent != null && sent != score;

  /// The score to show, and the one the **league table** counts, from the
  /// moment the report is sent: the awarded one when there is one. Null
  /// for a match that didn't finish until the FA decides.
  MatchScore? get counted => awarded?.score ?? (isFinished ? score : null);

  /// Scorers, player stats and suspensions from cards wait for this.
  bool get detailsCount => isApproved;

  /// The small lines under the score, for everyone.
  List<String> get labels => [
    if (awarded case final a?) ...[
      '${scoreText(a.score)}, awarded by the FA (${a.reason})',
      if (ending != 'noShow') 'Score on the pitch: ${scoreText(score)}',
    ] else if (!isFinished)
      switch (ending) {
        'abandoned' =>
          "Abandoned${minute == null ? '' : " at $minute'"}, "
              '${scoreText(score)}. The FA decides the result',
        'noShow' => 'Not played. The FA decides the result',
        _ => 'Walkover. The FA decides the result',
      },
    if (penalties case final p?) '${scoreText(p)} on penalties',
    if (isScoreCorrected) 'Score corrected by the FA',
    if (!isApproved) withTheFa,
  ];

  /// Until the FA approves the report.
  static const withTheFa = 'Report with the FA';

  static MatchResult? fromMap(Object? m) {
    final score = _score(m);
    if (m is! Map || score == null) return null;
    final a = m['awarded'];
    final awarded = _score(a);
    return MatchResult(
      score: score,
      isApproved: m['status'] == 'approved',
      ending: m['ending'] as String? ?? 'fullTime',
      minute: m['minute'] as int?,
      penalties: _score(m['penalties']),
      sent: _score(m['sent']),
      awarded: awarded == null
          ? null
          : AwardedResult(
              score: awarded,
              reason: (a as Map)['reason'] as String? ?? '',
              at: (a['at'] as Timestamp?)?.toDate(),
            ),
    );
  }
}
