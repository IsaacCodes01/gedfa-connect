import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ground.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart'
    show shortName;
import 'package:gedfa_connect/features/players/presentation/widgets/player_photo.dart';

/// One category of Season stats (HT7): how many in all, Players | Teams, and
/// everybody from the most down to 1; and what Overview's search finds.

final statLine = Colors.white.withValues(alpha: 0.13);

/// ⚽ 105 goals, on one line.
class StatsTotal extends StatelessWidget {
  const StatsTotal({super.key, required this.category, required this.total});

  final StatCategory category;
  final int total;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      StatIcon(category, size: 24),
      const SizedBox(width: 8),
      Text(
        '$total',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 25,
          fontWeight: FontWeight.w600,
          height: 1.1,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          category.unit,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.onNavySoft,
            fontSize: 12.5,
            height: 1.15,
          ),
        ),
      ),
    ],
  );
}

/// Players | Teams on the blue; [onSheet]: on a white (or dark) sheet.
class StatsSwitch extends StatelessWidget {
  const StatsSwitch({
    super.key,
    required this.left,
    required this.right,
    required this.onRight,
    required this.onChanged,
    this.onSheet = false,
  });

  final bool onSheet;
  final String left;
  final String right;
  final bool onRight;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final track = onSheet
        ? (dark ? AppColors.darkTrack : AppColors.track)
        : Colors.white.withValues(alpha: 0.12);
    final fill = onSheet ? scheme.surface : Colors.white;
    final onInk = onSheet ? scheme.onSurface : AppColors.heroDark;
    final offInk = onSheet ? scheme.onSurfaceVariant : Colors.white;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        children: [
          for (final (label, value) in [(left, false), (right, true)])
            Expanded(
              child: Semantics(
                button: true,
                selected: value == onRight,
                child: Material(
                  color: value == onRight ? fill : Colors.transparent,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onChanged(value),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 36),
                      alignment: Alignment.center,
                      child: OneLine(
                        Text(
                          label,
                          style: TextStyle(
                            color: value == onRight ? onInk : offInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// [text] with the part that was searched for in gold.
class _Found extends StatelessWidget {
  const _Found(this.text, {required this.query, required this.style});

  final String text;
  final String query;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    final at = q.isEmpty ? -1 : text.toLowerCase().indexOf(q);
    return Text.rich(
      TextSpan(
        children: [
          if (at < 0)
            TextSpan(text: text)
          else ...[
            TextSpan(text: text.substring(0, at)),
            TextSpan(
              text: text.substring(at, at + q.length),
              style: const TextStyle(
                color: AppColors.onGold,
                backgroundColor: AppColors.ghanaGold,
              ),
            ),
            TextSpan(text: text.substring(at + q.length)),
          ],
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// "F. Baah"; the whole name when the search is in the part left out.
String _nameFor(String name, String query) {
  final q = query.trim().toLowerCase();
  final short = shortName(name);
  return q.isNotEmpty &&
          !short.toLowerCase().contains(q) &&
          name.toLowerCase().contains(q)
      ? name
      : short;
}

/// The names, [shown] of them; the page asks for more as it scrolls.
class StatsRanking extends StatelessWidget {
  const StatsRanking({
    super.key,
    required this.category,
    required this.all,
    required this.query,
    required this.shown,
    required this.photos,
    required this.none,
    this.mine,
  });

  final StatCategory category;
  final List<StatRow> all;
  final String query;
  final int shown;

  /// Player ID → photo.
  final Map<String, String?> photos;
  final String none;

  /// The team whose own rows are lit up.
  final String? mine;

  @override
  Widget build(BuildContext context) {
    if (all.isEmpty) return NoStatsYet(category: category, line: none);
    final found = searchRows(all, query);
    if (found.isEmpty) return _Nobody(query);
    final most = all.first.count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in found.take(shown))
          _RankRow(
            row: r,
            split: category == StatCategory.cards,
            most: most,
            query: query,
            photo: photos[r.playerId],
            lit: r.team.id == mine,
          ),
        _End(shown: shown, all: found.length),
      ],
    );
  }
}

/// Overview's search: each team and player found, with all their numbers.
class StatsPeople extends StatelessWidget {
  const StatsPeople({
    super.key,
    required this.found,
    required this.query,
    required this.shown,
    required this.photos,
  });

  final List<StatSum> found;
  final String query;
  final int shown;
  final Map<String, String?> photos;

  @override
  Widget build(BuildContext context) => found.isEmpty
      ? _Nobody(query)
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final s in found.take(shown))
              _SumRow(sum: s, query: query, photo: photos[s.row.playerId]),
            _End(shown: shown, all: found.length),
          ],
        );
}

class _Nobody extends StatelessWidget {
  const _Nobody(this.query);

  final String query;

  @override
  Widget build(BuildContext context) => NoStatsYet(
    icon: Icons.search_rounded,
    title: 'No match for “${query.trim()}”',
    line: 'Try part of a name or a team.',
  );
}

/// "19 more while you scroll" or "All 31 shown".
class _End extends StatelessWidget {
  const _End({required this.shown, required this.all});

  final int shown;
  final int all;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: statLine)),
    ),
    child: Text(
      all > shown ? '${all - shown} more while you scroll' : 'All $all shown',
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.onNavySoft, fontSize: 12.5),
    ),
  );
}

class _SumRow extends StatelessWidget {
  const _SumRow({required this.sum, required this.query, this.photo});

  final StatSum sum;
  final String query;
  final String? photo;

  @override
  Widget build(BuildContext context) {
    final r = sum.row;
    final player = r.playerName;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: statLine)),
      ),
      child: Row(
        children: [
          if (player == null)
            StatCrest(r.team, size: 36)
          else
            StatPhoto(name: player, url: photo),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Found(
                  player == null ? r.team.name : _nameFor(player, query),
                  query: query,
                  style: _nameStyle,
                ),
                _Found(
                  player == null ? 'Team' : r.team.name,
                  query: player == null ? '' : query,
                  style: _smallStyle,
                ),
                if (sum.missed > 0)
                  Text(
                    '${sum.missed} '
                    '${sum.missed == 1 ? 'penalty' : 'penalties'} missed',
                    style: _smallStyle,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 9,
              runSpacing: 4,
              alignment: WrapAlignment.end,
              children: [
                for (final c in StatSum.counted)
                  if (c != StatCategory.penalties)
                    if (sum.numbers[c] case final n? when n > 0)
                      Semantics(
                        label: '$n ${c.unit}',
                        excludeSemantics: true,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            StatIcon(c, size: 16),
                            const SizedBox(width: 3),
                            Text(
                              '$n',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _nameStyle = TextStyle(
  color: Colors.white,
  fontSize: 14,
  fontWeight: FontWeight.w500,
);
const _smallStyle = TextStyle(color: AppColors.onNavySoft, fontSize: 12);

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.row,
    required this.split,
    required this.most,
    required this.query,
    this.photo,
    this.lit = false,
  });

  /// A row of my own team.
  final bool lit;
  final StatRow row;

  /// All cards: yellow and red apart.
  final bool split;
  final int most;
  final String query;
  final String? photo;

  @override
  Widget build(BuildContext context) {
    final r = row;
    final first = r.place == 1 && r.count > 0;
    final player = r.playerName;
    final line = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: lit ? Colors.transparent : statLine),
        ),
      ),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
            alignment: Alignment.center,
            decoration: first
                ? const ShapeDecoration(
                    color: AppColors.ghanaGold,
                    shape: StadiumBorder(),
                  )
                : null,
            width: MediaQuery.textScalerOf(context).scale(22),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${r.place}',
                style: TextStyle(
                  color: first ? AppColors.onGold : AppColors.onNavySoft,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          if (player == null)
            StatCrest(r.team, size: 36)
          else
            StatPhoto(name: player, url: photo, gold: first),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Found(
                  player == null ? r.team.name : _nameFor(player, query),
                  query: query,
                  style: _nameStyle,
                ),
                if (player != null)
                  _Found(r.team.name, query: query, style: _smallStyle),
                if (player == null && split) CardBar(row: r, most: most),
                if (r.missed > 0)
                  Text('${r.missed} missed', style: _smallStyle),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (player != null) ...[
            StatCrest(r.team, size: 26),
            const SizedBox(width: 10),
          ],
          if (split)
            CardCounts(row: r)
          else
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 28),
              child: Text(
                '${r.count}',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
    if (!lit) return line;
    // A little wider than the list
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -10,
          right: -10,
          top: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.ghanaGold.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        line,
      ],
    );
  }
}

/// A crest whose letters stay inside the circle with large text too.
class StatCrest extends StatelessWidget {
  const StatCrest(this.side, {super.key, required this.size});

  final FixtureSide side;
  final double size;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: FixtureCrest(side: side, size: size),
  );
}

/// The player's photo or initials; first place has a gold ring.
class StatPhoto extends StatelessWidget {
  const StatPhoto({
    super.key,
    required this.name,
    required this.url,
    this.gold = false,
    this.size = 38,
  });

  final String name;
  final String? url;
  final bool gold;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      foregroundDecoration: gold
          ? BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ghanaGold, width: 2.5),
            )
          : null,
      // White initials: it always lies on the blue
      child: Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(primary: Colors.white),
        ),
        child: PlayerAvatar(name: shortName(name), url: url, size: size),
      ),
    );
  }
}

/// How many cards beside the team with the most, yellow and red apart.
class CardBar extends StatelessWidget {
  const CardBar({super.key, required this.row, required this.most});

  final StatRow row;
  final int most;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: FractionallySizedBox(
      widthFactor: (row.count / most).clamp(0.0, 1.0),
      child: SplitBar(
        height: 8,
        parts: [
          (row.yellow, AppColors.ghanaGold),
          (row.red, AppColors.redGlow),
        ],
      ),
    ),
  );
}

/// 🟨 3 🟥 1, always both, so the columns line up.
class CardCounts extends StatelessWidget {
  const CardCounts({super.key, required this.row, this.hideNone = false});

  final StatRow row;
  final bool hideNone;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (glyph, n) in [
        (MatchGlyph.yellow, row.yellow),
        (MatchGlyph.red, row.red),
      ])
        if (n > 0 || !hideNone) ...[
          const SizedBox(width: 8),
          MatchIcon(glyph, size: 17),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 22),
            child: Text(
              '$n',
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
    ],
  );
}

/// One bar in coloured parts. A part of 0 isn't drawn.
class SplitBar extends StatelessWidget {
  const SplitBar({super.key, required this.parts, this.height = 12});

  final List<(int, Color)> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final drawn = [
      for (final p in parts)
        if (p.$1 > 0) p,
    ];
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (drawn.isEmpty) Expanded(child: _part(statLine)),
          for (final (i, (n, color)) in drawn.indexed) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(flex: n, child: _part(color)),
          ],
        ],
      ),
    );
  }

  static Widget _part(Color color) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}
