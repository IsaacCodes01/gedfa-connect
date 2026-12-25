import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/match_card.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';

/// W, D, L for one team; null when there is no score yet.
enum ResultMark {
  win('W'),
  draw('D'),
  loss('L');

  const ResultMark(this.letter);
  final String letter;

  /// For [teamId] in [f] with [score]; null without a score.
  static ResultMark? of(Fixture f, String teamId, MatchScore? score) {
    if (score == null) return null;
    final mine = f.isHome(teamId) ? score.home : score.away;
    final theirs = f.isHome(teamId) ? score.away : score.home;
    return mine > theirs
        ? win
        : mine < theirs
        ? loss
        : draw;
  }
}

const _days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
const _months = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MAY',
  'JUN',
  'JUL',
  'AUG',
  'SEP',
  'OCT',
  'NOV',
  'DEC',
];

/// A played match (MT-g, mockup MT4b), different on purpose from a match
/// to come: a navy date strip on the left, the two teams on two rows with
/// their scores (the winner bold, its score in a navy box; gold in dark
/// mode), then the ground. On the right FT for the FA, or the team's W /
/// D / L in a circle. Until the referee's report is approved (Phase 4)
/// the scores are "–", with a gold "Result to come" tag and "—" / "?".
class ResultCard extends StatelessWidget {
  const ResultCard({
    super.key,
    required this.fixture,
    this.score,
    this.teamId,
    this.onTap,
  });

  final Fixture fixture;

  /// The score that counts (`MatchResult.counted`); null before the
  /// report, and while the FA decides a match that didn't finish.
  final MatchScore? score;

  /// The team looking (team Fixtures): its W / D / L on the right.
  final String? teamId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final f = fixture;
    final k = f.kickoffAt!.toLocal();
    final score = this.score;
    final teamId = this.teamId;
    final group = f.ageGroup;
    final small = TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant);
    final border = dark ? AppColors.darkCardBorder : AppColors.cardBorder;
    final strip = TextStyle(
      color: Colors.white.withValues(alpha: 0.75),
      fontSize: 9,
      letterSpacing: 1,
      fontWeight: FontWeight.w700,
    );

    final Widget side;
    if (teamId != null) {
      side = ResultCircle(mark: ResultMark.of(f, teamId, score));
    } else {
      side = Text(
        score == null ? '—' : 'FT',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: scheme.onSurfaceVariant,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: onTap != null,
        label:
            '${f.home.name} ${score?.home ?? ''} , ${f.away.name} '
            '${score?.away ?? ''}, ${score == null ? 'result to come' : 'full time'}'
            '${f.result == null ? '' : '. ${f.result!.labels.join('. ')}'}',
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: dark
                ? null
                : const [
                    BoxShadow(
                      color: AppColors.trayShadow,
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
          ),
          child: Material(
            color: scheme.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: border),
            ),
            child: InkWell(
              onTap: onTap,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The date strip: SAT 2 JAN
                    Container(
                      width: 48,
                      color: dark ? AppColors.darkResultStrip : AppColors.navy,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(_days[k.weekday - 1], style: strip),
                          Text(
                            '${k.day}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          Text(_months[k.month - 1], style: strip),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 9, 10, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (group != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: TonePill(group.label, PillTone.violet),
                              ),
                            _TeamLine(
                              side: f.home,
                              goals: score?.home,
                              other: score?.away,
                            ),
                            _TeamLine(
                              side: f.away,
                              goals: score?.away,
                              other: score?.home,
                            ),
                            const SizedBox(height: 6),
                            const DashedLine(),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                if (score == null && f.result == null) ...[
                                  // Up to 3/5 of the row, so it stays whole
                                  // on a phone and never pushes out
                                  const Flexible(
                                    flex: 3,
                                    child: TonePill(
                                      'Result to come',
                                      PillTone.gold,
                                      icon: Icons.hourglass_top_rounded,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                // The ground takes what is left
                                Expanded(
                                  flex: 2,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 14,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 2),
                                      Flexible(
                                        child: Text(
                                          f.venue,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: small,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            // "Report with the FA", "awarded by the FA…"
                            for (final label
                                in f.result?.labels ?? const <String>[])
                              Text(label, style: small.copyWith(height: 1.5)),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      width: 46,
                      decoration: BoxDecoration(
                        border: Border(left: BorderSide(color: border)),
                      ),
                      alignment: Alignment.center,
                      child: side,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One team's row: small crest, name, score box.
class _TeamLine extends StatelessWidget {
  const _TeamLine({required this.side, this.goals, this.other});

  final FixtureSide side;
  final int? goals;
  final int? other;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final goals = this.goals;
    final other = this.other;
    final won = goals != null && other != null && goals > other;
    final lost = goals != null && other != null && goals < other;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          FixtureCrest(side: side, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              side.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: won ? FontWeight.w700 : FontWeight.w500,
                color: lost ? scheme.onSurfaceVariant : scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 26,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: won
                  ? (dark ? AppColors.ghanaGold : AppColors.navy)
                  : dashboardTrack(context),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              goals == null ? '–' : '$goals',
              style: TextStyle(
                fontSize: goals == null ? 13 : 14,
                fontWeight: goals == null ? FontWeight.w600 : FontWeight.w800,
                color: won
                    ? (dark ? AppColors.navy : Colors.white)
                    : goals == null
                    ? scheme.onSurfaceVariant
                    : scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A round W (green), D (grey) or L (red); "?" on grey before the score.
class ResultCircle extends StatelessWidget {
  const ResultCircle({
    super.key,
    required this.mark,
    this.size = 28,
    this.ring = false,
  });

  final ResultMark? mark;
  final double size;

  /// A light ring (on the navy summary card).
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = this.mark;
    final (fill, ink) = switch (mark) {
      ResultMark.win => (AppColors.greenInk, Colors.white),
      ResultMark.draw => (AppColors.tileGrey, Colors.white),
      ResultMark.loss => (AppColors.ghanaRed, Colors.white),
      null =>
        ring
            ? (AppColors.track, AppColors.muted)
            : (dashboardTrack(context), scheme.onSurfaceVariant),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: ring
            ? Border.all(color: Colors.white.withValues(alpha: 0.35), width: 2)
            : null,
      ),
      child: Text(
        mark?.letter ?? '?',
        style: TextStyle(
          fontSize: size * 0.45,
          fontWeight: FontWeight.w800,
          color: ink,
        ),
      ),
    );
  }
}
