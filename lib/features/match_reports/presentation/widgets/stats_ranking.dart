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

/// One category of Season stats (HT7): how many in all, Players | Teams,
/// the search, and everybody from the most down to 1.

final statLine = Colors.white.withValues(alpha: 0.13);

/// "105 / goals · Division"
class StatsTotal extends StatelessWidget {
  const StatsTotal({
    super.key,
    required this.category,
    required this.total,
    required this.line,
  });

  final StatCategory category;
  final int total;
  final String line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 14),
    child: Row(
      children: [
        Container(
          width: 58,
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
          ),
          child: StatIcon(category, size: 34),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$total',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  height: 1.05,
                ),
              ),
              Text(
                line,
                style: const TextStyle(
                  color: AppColors.onNavySoft,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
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

class StatsSearch extends StatelessWidget {
  const StatsSearch({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(99),
      borderSide: BorderSide(color: color, width: 2),
    );
    return TextField(
      key: const ValueKey('statSearch'),
      controller: controller,
      onChanged: (_) => onChanged(),
      textInputAction: TextInputAction.search,
      cursorColor: AppColors.ghanaGold,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.onNavySoft, fontSize: 14),
        isDense: true,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.12),
        contentPadding: const EdgeInsets.symmetric(vertical: 11),
        prefixIcon: const Icon(Icons.search_rounded, color: Colors.white),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.close_rounded, size: 20),
                color: Colors.white,
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
              ),
        enabledBorder: border(Colors.transparent),
        focusedBorder: border(AppColors.ghanaGold),
      ),
    );
  }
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
  });

  final StatCategory category;
  final List<StatRow> all;
  final String query;
  final int shown;

  /// Player ID → photo.
  final Map<String, String?> photos;
  final String none;

  @override
  Widget build(BuildContext context) {
    if (all.isEmpty) return NoStatsYet(category: category, line: none);
    final found = searchRows(all, query);
    if (found.isEmpty) {
      return NoStatsYet(
        icon: Icons.search_rounded,
        title: 'No match for “${query.trim()}”',
        line: 'Try another name.',
      );
    }
    final most = all.first.count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in found.take(shown))
          _RankRow(
            row: r,
            split: category == StatCategory.cards,
            most: most,
            photo: photos[r.playerId],
          ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: statLine)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (found.length > shown) ...[
                // Drawn still: the names are here before anyone sees it, and
                // a turning one would keep the phone busy below the screen
                SizedBox.square(
                  dimension: 13,
                  child: CircularProgressIndicator(
                    value: 0.25,
                    strokeWidth: 2,
                    color: AppColors.ghanaGold,
                    backgroundColor: Colors.white.withValues(alpha: 0.3),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  found.length > shown
                      ? 'Loading more, $shown of ${found.length}'
                      : 'All ${found.length} shown',
                  style: const TextStyle(
                    color: AppColors.onNavySoft,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.row,
    required this.split,
    required this.most,
    this.photo,
  });

  final StatRow row;

  /// All cards: yellow and red apart.
  final bool split;
  final int most;
  final String? photo;

  @override
  Widget build(BuildContext context) {
    final r = row;
    final first = r.place == 1 && r.count > 0;
    final player = r.playerName;
    const small = TextStyle(color: AppColors.onNavySoft, fontSize: 12);
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: statLine)),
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
            _Photo(name: player, url: photo, gold: first),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player == null ? r.team.name : shortName(player),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (player != null) Text(r.team.name, style: small),
                if (player == null && split) CardBar(row: r, most: most),
                if (r.missed > 0) Text('${r.missed} missed', style: small),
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
class _Photo extends StatelessWidget {
  const _Photo({required this.name, required this.url, required this.gold});

  final String name;
  final String? url;
  final bool gold;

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
        child: PlayerAvatar(name: shortName(name), url: url, size: 38),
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
