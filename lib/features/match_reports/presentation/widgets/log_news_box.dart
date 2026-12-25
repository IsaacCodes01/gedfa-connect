import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// "Filled from the live log of N. Boateng, 4th official. 1 card needs a
/// reason."
class FilledFromLog extends StatelessWidget {
  const FilledFromLog({
    super.key,
    required this.log,
    required this.reasonsMissing,
  });

  final LiveLog log;
  final int reasonsMissing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text.rich(
          TextSpan(
            text: 'Filled from the live log of ${log.byLine}. ',
            children: [
              TextSpan(
                text: reasonsMissingText(reasonsMissing),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

String reasonsMissingText(int n) => switch (n) {
  0 => 'Every card has a reason.',
  1 => '1 card needs a reason.',
  _ => '$n cards need a reason.',
};

/// "New from the live log" (4a2): entries the referee doesn't have, each
/// with Add; Add all leaves out what they seem to have already.
class LogNewsBox extends StatelessWidget {
  const LogNewsBox({
    super.key,
    required this.fixture,
    required this.report,
    required this.news,
    required this.onAdd,
    required this.onSkip,
  });

  final Fixture fixture;
  final MatchReport report;
  final List<LogNews> news;
  final ValueChanged<List<MatchEvent>> onAdd;

  /// "I have this already": it leaves the box, the report stays.
  final ValueChanged<MatchEvent> onSkip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = AccentTone.gold.foreground(isDark);
    final fresh = [
      for (final n in news)
        if (n.isFresh) n.event,
    ];
    const label = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    final radius = BorderRadius.circular(14);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Material(
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AppColors.goldDeep, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: AccentTone.gold.background(isDark),
              padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'New from the live log (${news.length})',
                      style: label.copyWith(fontSize: 13.5, color: gold),
                    ),
                  ),
                  if (fresh.length > 1)
                    TextButton(
                      onPressed: () => onAdd(fresh),
                      style: TextButton.styleFrom(
                        foregroundColor: gold,
                        minimumSize: const Size(64, 44),
                      ),
                      child: Text(
                        fresh.length < news.length
                            ? 'Add all (${fresh.length})'
                            : 'Add all',
                        style: label.copyWith(
                          color: gold,
                          decoration: TextDecoration.underline,
                          decorationColor: gold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            for (final n in news) ...[
              Divider(height: 1, color: scheme.outline),
              _row(context, n, label),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, LogNews n, TextStyle label) {
    final scheme = Theme.of(context).colorScheme;
    final e = n.event;
    final (detail, warn) = _detail(n);
    String who(String? id) => report.personText(e.teamId, id, name: shortName);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Text(
              e.minuteText,
              maxLines: 1,
              softWrap: false,
              style: label,
            ),
          ),
          MatchIcon(MatchGlyph.of(e), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.isSub
                      ? '${who(e.onId)} for ${who(e.playerId)}'
                      : who(e.playerId),
                  style: label.copyWith(height: 1.3),
                ),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.3,
                    color: warn ? scheme.error : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (!n.isFresh)
            TextButton(
              onPressed: () => onSkip(e),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                foregroundColor: scheme.onSurfaceVariant,
              ),
              child: Text('Skip', style: label),
            ),
          TextButton(
            onPressed: () => onAdd([e]),
            style: TextButton.styleFrom(
              minimumSize: const Size(52, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            // A corrected entry takes the place of the one taken before
            child: Text(n.changed ? 'Use' : 'Add', style: label),
          ),
        ],
      ),
    );
  }

  (String, bool) _detail(LogNews n) {
    final e = n.event, mine = n.mine;
    if (mine != null) {
      if (!n.changed) return ('You have this at ${mine.minuteText}', true);
      return (
        'Corrected in the log. You have '
            '${report.personText(mine.teamId, mine.playerId, name: shortName)}, '
            '${mine.minuteText}',
        true,
      );
    }
    final team = fixture.isHome(e.teamId)
        ? fixture.home.shortName
        : fixture.away.shortName;
    if (e.isGoal && e.goal == GoalKind.own) return ('Own goal ($team)', false);
    final extra = switch (e.goal) {
      GoalKind.penalty when e.isGoal => 'Penalty',
      _ => e.reason,
    };
    return (extra == null ? team : '$team · $extra', false);
  }
}
