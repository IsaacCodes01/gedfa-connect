import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';

/// SO-c: the small sums behind the More screen's profile facts and tiles.
/// Plain Dart (no Flutter, no Firebase), so they are easy to test.
class MoreFacts {
  const MoreFacts._();

  /// The next match still to be played: scheduled, with a kick-off from
  /// [now] on. Null when there is none.
  static Fixture? nextMatch(List<Fixture> fixtures, DateTime now) {
    Fixture? next;
    for (final f in fixtures) {
      final k = f.kickoffAt;
      if (!f.isScheduled || k == null || k.isBefore(now)) continue;
      if (next == null || k.isBefore(next.kickoffAt!)) next = f;
    }
    return next;
  }

  /// "Division", "Juvenile" or "Both" for a club's competitions.
  static String competitionLabel(Set<Competition> categories) {
    if (categories.length > 1) return 'Both';
    if (categories.contains(Competition.juvenile)) return 'Juvenile';
    return 'Division';
  }

  /// How many teams have paid the whole season fee ([fee]); [totals] is
  /// what each club account has paid (by `requestUid`).
  static int teamsFullyPaid(
    List<Team> teams,
    Map<String, int> totals,
    int fee,
  ) => teams.where((t) => (totals[t.requestUid] ?? 0) >= fee).length;

  /// "today", "yesterday", "3 days ago", or "5 Nov" after a week.
  static String whenSent(
    DateTime sent,
    DateTime now,
    String Function(DateTime) date,
  ) {
    final a = DateTime(sent.year, sent.month, sent.day);
    final b = DateTime(now.year, now.month, now.day);
    final days = b.difference(a).inDays;
    if (days <= 0) return 'today';
    if (days == 1) return 'yesterday';
    if (days < 7) return '$days days ago';
    return date(sent);
  }
}
