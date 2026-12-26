import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/domain/dashboard_stats.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';

/// Players by competition (2.12b): approved players in Division and in
/// each juvenile age group, as bars against the biggest one.
class CompetitionChart extends StatelessWidget {
  const CompetitionChart({super.key, required this.stats, this.card = true});

  /// False: only the chart, inside [PlayersCard] (HT6).
  final bool card;

  final DashboardStats stats;

  static const _blue = [AppColors.deepBlue, AppColors.brandBlue];
  static const _green = [AppColors.greenInk, AppColors.greenGlow];

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final scheme = Theme.of(context).colorScheme;
    final rows = [
      ('Division', s.division, _blue),
      for (final g in AgeGroup.values.reversed)
        ('Juvenile ${g.label}', s.juvenileByGroup[g] ?? 0, _green),
    ];
    final biggest = rows.fold<int>(0, (m, r) => r.$2 > m ? r.$2 : m);
    final waiting = s.waitingDivision + s.waitingJuvenile;

    // MT8: only the card behind the chart changes (a blue wash and faint
    // bars in the corner); the chart is as it was
    return _ChartCard(
      card: card,
      wash: AppColors.deepBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${s.approved} approved',
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          Text(
            waiting == 0
                ? 'Nobody waiting'
                : '+ $waiting waiting (${s.waitingDivision} Division, '
                      '${s.waitingJuvenile} Juvenile)',
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          for (final (name, value, colors) in rows) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '$value',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            GrowingBar(
              fraction: biggest == 0 ? 0 : value / biggest,
              colors: colors,
            ),
          ],
        ],
      ),
    );
  }
}

/// Players by position (2.12b): GK, DEF, MID and FWD in Ghana colours as
/// one bar in four parts, with a Division | Juvenile switch.
class PositionChart extends StatefulWidget {
  const PositionChart({super.key, required this.stats, this.card = true});

  /// False: only the chart, inside [PlayersCard] (HT6).
  final bool card;

  final DashboardStats stats;

  @override
  State<PositionChart> createState() => _PositionChartState();
}

class _PositionChartState extends State<PositionChart> {
  bool _juvenile = false;

  static Color _colorOf(PositionGroup g, bool isDark) => switch (g) {
    PositionGroup.gk => isDark ? AppColors.ghanaGold : AppColors.goldDeep,
    PositionGroup.def => isDark ? AppColors.darkPrimary : AppColors.brandBlue,
    PositionGroup.mid => isDark ? AppColors.darkGreen : AppColors.greenInk,
    PositionGroup.fwd => isDark ? AppColors.redGlow : AppColors.ghanaRed,
  };

  static String _plural(PositionGroup g) => switch (g) {
    PositionGroup.gk => 'Goalkeepers',
    PositionGroup.def => 'Defenders',
    PositionGroup.mid => 'Midfielders',
    PositionGroup.fwd => 'Forwards',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final counts = _juvenile
        ? widget.stats.juvenilePositions
        : widget.stats.divisionPositions;
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    final groups = PositionGroup.values;

    // MT8: a green wash and faint bars behind the chart
    return _ChartCard(
      card: widget.card,
      wash: AppColors.greenInk,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$total ${_juvenile ? 'Juvenile' : 'Division'} players',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Main position',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              // Shrinks with very large text instead of overflowing
              FittedBox(
                fit: BoxFit.scaleDown,
                child: _Switch(
                  juvenile: _juvenile,
                  onChanged: (v) => setState(() => _juvenile = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // One bar in four parts; it grows from the left once
          SizedBox(
            height: 18,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: total == 0
                  ? ColoredBox(color: dashboardTrack(context))
                  : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: dashboardMotion(context),
                      curve: Curves.easeOutCubic,
                      builder: (_, f, child) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: f,
                          heightFactor: 1,
                          child: child,
                        ),
                      ),
                      child: Row(
                        // Without this the parts have no height at all
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final g in groups)
                            if ((counts[g] ?? 0) > 0)
                              Expanded(
                                flex: counts[g]!,
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: g == groups.last ? 0 : 3,
                                  ),
                                  child: ColoredBox(color: _colorOf(g, isDark)),
                                ),
                              ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: 10),
            Row(
              children: [
                for (var col = 0; col < 2; col++) ...[
                  if (col > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _Legend(
                      name: _plural(groups[row * 2 + col]),
                      code: groups[row * 2 + col].code,
                      value: counts[groups[row * 2 + col]] ?? 0,
                      total: total,
                      color: _colorOf(groups[row * 2 + col], isDark),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.name,
    required this.code,
    required this.value,
    required this.total,
    required this.color,
  });

  final String name;
  final String code;
  final int value;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = total == 0 ? 0 : (value * 100 / total).round();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 30,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name · $code',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      CountUpText(
                        value,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$percent%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant,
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

/// The small "Division | Juvenile" pill switch.
class _Switch extends StatelessWidget {
  const _Switch({required this.juvenile, required this.onChanged});

  final bool juvenile;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget side(String label, bool value) {
      final on = juvenile == value;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: dashboardMotion(context) ~/ 3,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: on ? scheme.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
              boxShadow: on
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: on ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dashboardTrack(context),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [side('Division', false), side('Juvenile', true)],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.card,
    required this.wash,
    required this.child,
  });

  final bool card;
  final Color wash;
  final Widget child;

  @override
  Widget build(BuildContext context) => card
      ? DashboardCard(
          padding: const EdgeInsets.all(16),
          wash: wash,
          corner: const GhostBars(),
          child: child,
        )
      : child;
}

/// One Players tile on the FA's phone (HT6): Competition | Position, in the
/// same place. The two charts are as they were.
class PlayersCard extends StatefulWidget {
  const PlayersCard({super.key, required this.stats});

  final DashboardStats stats;

  @override
  State<PlayersCard> createState() => _PlayersCardState();
}

class _PlayersCardState extends State<PlayersCard> {
  bool _position = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget half(String label, bool value) {
      final on = _position == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _position = value),
            child: AnimatedContainer(
              duration: dashboardMotion(context) ~/ 3,
              constraints: const BoxConstraints(minHeight: 36),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on
                    ? dark
                          ? AppColors.darkNavPill
                          : scheme.surface
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(99),
                boxShadow: [
                  if (on)
                    const BoxShadow(
                      color: AppColors.softShadow,
                      blurRadius: 5,
                      offset: Offset(0, 1),
                      spreadRadius: -2,
                    ),
                ],
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: on ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return _ChartCard(
      card: true,
      wash: _position ? AppColors.greenInk : AppColors.deepBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: dashboardTrack(context),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              children: [half('Competition', false), half('Position', true)],
            ),
          ),
          const SizedBox(height: 16),
          if (_position)
            PositionChart(stats: widget.stats, card: false)
          else
            CompetitionChart(stats: widget.stats, card: false),
        ],
      ),
    );
  }
}

/// The faint bar-chart picture in the corner of a chart card (MT8).
class GhostBars extends StatelessWidget {
  const GhostBars({super.key, this.ink});

  /// Default: a hint of the text colour. On a navy card: white.
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink =
        this.ink ??
        Theme.of(
          context,
        ).colorScheme.onSurface.withValues(alpha: dark ? 0.10 : 0.07);
    return Padding(
      // The card puts its corner picture 12 / 14 px over the edge
      padding: const EdgeInsets.only(right: 22, bottom: 20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final height in const [34.0, 58.0, 44.0, 80.0, 64.0]) ...[
            Container(
              width: 18,
              height: height,
              decoration: BoxDecoration(
                color: ink,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
              ),
            ),
            if (height != 64.0) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}
