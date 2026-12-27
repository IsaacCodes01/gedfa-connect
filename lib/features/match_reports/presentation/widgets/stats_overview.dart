import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/player_charts.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ground.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ranking.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart'
    show shortName;

const _white = TextStyle(color: Colors.white, fontSize: 13);
const _soft = TextStyle(color: AppColors.onNavySoft, fontSize: 12);

TextStyle _bold(double size) =>
    TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w600);

/// Overview (HT7): the Matches block, Goals, Results, Players and
/// Discipline; on a laptop in two columns.
class StatsOverview extends StatelessWidget {
  const StatsOverview({
    super.key,
    required this.stats,
    required this.photos,
    required this.wide,
  });

  final SeasonStats stats;

  /// Player ID → photo.
  final Map<String, String?> photos;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final left = [_Matches(stats), _Goals(stats), _Results(stats)];
    final right = [_Players(stats, photos), _Discipline(stats)];
    Widget column(List<Widget> parts) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: parts);
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: column(left)),
              const SizedBox(width: 44),
              Expanded(child: column(right)),
            ],
          )
        : column([...left, ...right]);
  }
}

/// A part: its title, and the sum at the right.
class _Part extends StatelessWidget {
  const _Part({required this.title, this.sum, required this.children});

  final String title;
  final String? sum;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(title, style: _bold(15.5)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                sum ?? '',
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ...children,
      ],
    ),
  );
}

class _Under extends StatelessWidget {
  const _Under(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(text, style: _bold(12.5)),
  );
}

/// One line between thin rules.
class _Line extends StatelessWidget {
  const _Line({required this.children, this.low = false});

  final List<Widget> children;
  final bool low;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: low ? 0 : 46),
    padding: EdgeInsets.symmetric(vertical: low ? 7 : 9),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: statLine)),
    ),
    child: Row(children: children),
  );
}

// ---------- Matches ----------

class _Matches extends StatelessWidget {
  const _Matches(this.stats);

  final SeasonStats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final waiting = s.waitingForReport;
    // One small bar for each match, 60 at most
    final bars = math.min(s.planned, 60);
    final gold = s.planned == 0
        ? 0
        : (s.played / s.planned * bars).round().clamp(0, bars);
    final box = Color.alphaBlend(
      Colors.white.withValues(alpha: 0.1),
      Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkBackground
          : AppColors.heroDark,
    );
    final postponed = _Count(
      icon: Icons.event_repeat_rounded,
      color: AppColors.ghanaGold,
      count: s.postponed,
      label: 'postponed',
      line: 'waiting for a date',
    );
    final cancelled = _Count(
      icon: Icons.event_busy_rounded,
      color: AppColors.redGlow,
      count: s.cancelled,
      label: 'cancelled',
      line: 'not played',
    );
    return _Part(
      title: 'Matches',
      sum: '${s.stillToPlay} still to play',
      children: [
        const SizedBox(height: 4),
        // The gold edge follows the round corners
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            // Gold only along the top
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.ghanaGold, AppColors.ghanaGold, box, box],
              stops: const [0, 0.4, 0.4, 1],
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(18),
              bottom: Radius.circular(6),
            ),
          ),
          padding: const EdgeInsets.only(top: 3),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: box,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
                bottom: Radius.circular(6),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -12,
                  bottom: -12,
                  child: ExcludeSemantics(
                    child: GhostBars(ink: Colors.white.withValues(alpha: 0.10)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            '${s.played}',
                            style: _bold(48).copyWith(height: 1),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('played', style: _bold(16)),
                                Text(
                                  'of ${s.planned} matches',
                                  style: _soft.copyWith(fontSize: 12.5),
                                ),
                                if (waiting > 0)
                                  Text(
                                    '$waiting more without an approved report',
                                    style: _soft,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 13),
                      SizedBox(
                        height: 12,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < bars; i++) ...[
                              if (i > 0) const SizedBox(width: 2),
                              Expanded(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: i < gold
                                        ? AppColors.ghanaGold
                                        : Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, box) =>
              // Too narrow for two (a small phone, large text): a word would
              // break in the middle
              box.maxWidth < MediaQuery.textScalerOf(context).scale(326)
              ? Column(
                  children: [postponed, const SizedBox(height: 4), cancelled],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: postponed),
                    const SizedBox(width: 4),
                    Expanded(child: cancelled),
                  ],
                ),
        ),
        const SizedBox(height: 4),
        // Protests come beside it with 4e
        _Count(
          icon: Icons.gavel_rounded,
          color: AppColors.statBlue,
          count: s.awarded,
          label: 'awarded',
          line: 'Art. 33',
          last: true,
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({
    required this.icon,
    required this.color,
    required this.count,
    required this.label,
    required this.line,
    this.last = false,
  });

  final IconData icon;
  final Color color;
  final int count;
  final String label;
  final String line;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    // Two lines under each other fit: both boxes are as high
    constraints: BoxConstraints(
      minHeight: MediaQuery.textScalerOf(context).scale(72),
    ),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.vertical(
        top: const Radius.circular(6),
        bottom: Radius.circular(last ? 18 : 6),
      ),
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 22, color: AppColors.ink),
        ),
        const SizedBox(width: 9),
        Text('$count', style: _bold(24)),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _bold(12.5).copyWith(height: 1.3)),
              Text(line, style: _soft.copyWith(fontSize: 11)),
            ],
          ),
        ),
      ],
    ),
  );
}

// ---------- Goals and results ----------

/// Two or three numbers with their colour, over one bar in those parts.
class _Split extends StatelessWidget {
  const _Split(this.parts);

  final List<(int, String, Color)> parts;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 8),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (n, label, color)) in parts.indexed)
              Expanded(
                child: Column(
                  crossAxisAlignment: i == 0
                      ? CrossAxisAlignment.start
                      : i == parts.length - 1
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.center,
                  children: [
                    Text('$n', style: _bold(17)),
                    Text.rich(
                      TextSpan(
                        children: [
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Container(
                              width: 9,
                              height: 9,
                              margin: const EdgeInsets.only(right: 5),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                          TextSpan(text: label),
                        ],
                      ),
                      style: _white.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        SplitBar(parts: [for (final (n, _, color) in parts) (n, color)]),
      ],
    ),
  );
}

class _Goals extends StatelessWidget {
  const _Goals(this.stats);

  final SeasonStats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final kinds = [for (final k in GoalKind.values) (k.label, s.goalsOf(k))];
    final most = kinds.fold(1, (m, k) => math.max(m, k.$2));
    final perMatch = s.played == 0 ? 0.0 : s.goals / s.played;
    return _Part(
      title: 'Goals',
      sum: '${s.goals} in all · ${perMatch.toStringAsFixed(1)} a match',
      children: [
        _Split([
          (s.homeGoals, 'Home sides', AppColors.ghanaGold),
          (s.awayGoals, 'Away sides', AppColors.statBlue),
        ]),
        for (final (label, n) in kinds)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(80),
                  child: Text(label, style: _white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 9,
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: statLine,
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(4),
                      ),
                    ),
                    child: FractionallySizedBox(
                      widthFactor: n / most,
                      heightFactor: 1,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.ghanaGold,
                          borderRadius: BorderRadius.horizontal(
                            right: Radius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 24),
                  child: Text(
                    '$n',
                    textAlign: TextAlign.right,
                    style: _bold(13),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Results extends StatelessWidget {
  const _Results(this.stats);

  final SeasonStats stats;

  static String _text((Fixture, MatchScore)? m) => m == null
      ? 'None'
      : '${m.$1.home.shortName} ${scoreText(m.$2)} ${m.$1.away.shortName}';

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final best = s.biggestWin, most = s.mostGoals;
    final clean = s.ranking(StatCategory.cleanSheets, teams: true);
    Widget record(IconData icon, String label, String line, String value) =>
        _Line(
          children: [
            Icon(icon, size: 20, color: AppColors.ghanaGold),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: _white.copyWith(fontSize: 13.5)),
                  if (line.isNotEmpty) Text(line, style: _soft),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(value, style: _bold(17)),
          ],
        );
    return _Part(
      title: 'Results',
      sum: s.results == 1 ? '1 match' : '${s.results} matches',
      children: [
        _Split([
          (s.homeWins, 'Home wins', AppColors.ghanaGold),
          (s.draws, 'Draws', AppColors.darkMuted),
          (s.awayWins, 'Away wins', AppColors.statBlue),
        ]),
        record(
          Icons.emoji_events_rounded,
          'Biggest win',
          best == null
              ? ''
              : (best.$2.home > best.$2.away ? best.$1.home : best.$1.away)
                    .name,
          _text(best),
        ),
        record(
          Icons.sports_soccer_rounded,
          'Most goals in a match',
          most == null ? '' : '${most.$2.home + most.$2.away} goals',
          _text(most),
        ),
        record(
          Icons.front_hand_rounded,
          'Clean sheets',
          clean.isEmpty
              ? 'None yet'
              : 'Most: ${clean.first.team.name}, ${clean.first.count}',
          '${s.total(StatCategory.cleanSheets)}',
        ),
      ],
    );
  }
}

// ---------- Players and discipline ----------

class _Players extends StatelessWidget {
  const _Players(this.stats, this.photos);

  final SeasonStats stats;
  final Map<String, String?> photos;

  @override
  Widget build(BuildContext context) => _Part(
    title: 'Players',
    children: [
      for (final (i, (title, category)) in const [
        ('Top scorers', StatCategory.goals),
        ('Most assists', StatCategory.assists),
        ('Most cards', StatCategory.cards),
      ].indexed) ...[
        if (i > 0) const SizedBox(height: 2),
        _Under(title),
        if (stats.ranking(category).isEmpty)
          const _Line(children: [Text('None yet', style: _white)]),
        for (final r in stats.ranking(category).take(3))
          _Line(
            children: [
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(12),
                child: Text(
                  '${r.place}',
                  style: _bold(13.5).copyWith(color: AppColors.onNavySoft),
                ),
              ),
              const SizedBox(width: 11),
              StatPhoto(name: r.name, url: photos[r.playerId], size: 34),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shortName(r.name),
                      style: _white.copyWith(fontSize: 13.5),
                    ),
                    Text(r.team.name, style: _soft),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (category == StatCategory.cards)
                CardCounts(row: r, hideNone: true)
              else ...[
                StatIcon(category, size: 18),
                const SizedBox(width: 11),
                Text('${r.count}', style: _bold(17)),
              ],
            ],
          ),
      ],
    ],
  );
}

class _Discipline extends StatelessWidget {
  const _Discipline(this.stats);

  final SeasonStats stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final teams = s.ranking(StatCategory.cards, teams: true);
    return _Part(
      title: 'Discipline',
      sum: s.cards == 1 ? '1 card' : '${s.cards} cards',
      children: [
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (n, label, color)) in [
              (s.yellows, 'yellow', AppColors.ghanaGold),
              (s.straightReds, 'straight red', AppColors.redGlow),
              (s.secondYellows, 'second yellow', AppColors.redGlow),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.only(left: 10),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: color, width: 3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$n', style: _bold(26).copyWith(height: 1.15)),
                      Text(label, style: _white.copyWith(fontSize: 11.8)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        if (teams.isNotEmpty) ...[
          const _Under('Teams with most cards'),
          for (final r in teams.take(3))
            _Line(
              children: [
                StatCrest(r.team, size: 30),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.team.name, style: _white.copyWith(fontSize: 13.5)),
                      CardBar(row: r, most: teams.first.count),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CardCounts(row: r),
              ],
            ),
          const SizedBox(height: 2),
          const _Under('Most common reasons'),
          for (final (reason, n) in s.reasons.take(5))
            _Line(
              low: true,
              children: [
                Expanded(
                  child: Text(reason, style: _white.copyWith(fontSize: 13.5)),
                ),
                const SizedBox(width: 8),
                Text('$n', style: _bold(15)),
              ],
            ),
        ],
      ],
    );
  }
}
