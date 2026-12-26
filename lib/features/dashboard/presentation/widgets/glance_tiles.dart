import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/features/dashboard/domain/dashboard_stats.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:go_router/go_router.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';

/// League at a glance (2.12b): teams, players approved, fees collected
/// (every FA official sees it) and squads ready. 2 by 2 on phones, 4 in a
/// row on wide screens. Each tile opens its screen, with the way back to
/// Home.
class GlanceTiles extends StatelessWidget {
  const GlanceTiles({super.key, required this.stats, required this.wide});

  final DashboardStats stats;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final feePercent = s.due == 0 ? 0 : (s.collected * 100 / s.due).round();

    final tiles = [
      GlanceTile(
        icon: AppIcons.teamCrest,
        tone: AccentTone.blue,
        value: s.teams,
        label: 'Teams',
        detail:
            '${s.bothCompetitions} in both competitions · '
            '${s.suspended} suspended',
        route: Routes.admin,
      ),
      GlanceTile(
        icon: AppIcons.players,
        tone: AccentTone.green,
        value: s.approved,
        label: 'Players approved',
        detail: '${s.division} Division · ${s.juvenile} Juvenile',
        chip: s.approvedThisWeek > 0
            ? '+${s.approvedThisWeek} this week'
            : null,
        route: Routes.adminPlayers,
      ),
      GlanceTile(
        icon: Icons.account_balance_wallet_rounded,
        tone: AccentTone.gold,
        value: s.collected,
        prefix: 'GH₵',
        label: 'Fees collected',
        progress: s.due == 0 ? 0 : s.collected / s.due,
        progressColors: const [AppColors.ghanaGreen, AppColors.greenGlow],
        detail: s.owing == 0
            ? 'Every team has paid ${cedis(Season.fee)}'
            : '$feePercent% of ${cedis(s.due)} · '
                  '${s.owing} ${s.owing == 1 ? 'team' : 'teams'} owing',
        route: Routes.adminFees,
      ),
      GlanceTile(
        icon: Icons.fact_check_rounded,
        tone: AccentTone.violet,
        value: s.squadsReady,
        suffix: 'of ${s.divisionTeams}',
        label: 'Squads ready',
        progress: s.divisionTeams == 0 ? 0 : s.squadsReady / s.divisionTeams,
        progressColors: const [AppColors.violetInk, AppColors.violetGlow],
        detail: '${s.squadSize}+ approved Division players',
        route: Routes.adminPlayers,
      ),
    ];

    // Every tile has the same fixed parts, so they line up without being
    // measured (no IntrinsicHeight: on web the font loads late)
    Widget row(List<Widget> items) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) SizedBox(width: wide ? 16 : 10),
          Expanded(child: items[i]),
        ],
      ],
    );

    if (wide) return row(tiles);
    return Column(
      children: [
        row(tiles.sublist(0, 2)),
        const SizedBox(height: 10),
        row(tiles.sublist(2)),
      ],
    );
  }
}

/// One tile (2.12b), also on the team's Home (TDb); the More-tile look
/// since MT-l (mockup MT8): a soft wash of the tile's colour at the top,
/// a solid square with a white icon, the round ↗, a faint big icon in the
/// corner; the number, the name, then the detail and its bar, pill or age
/// tags at the bottom. [route] opens with `from=home` (the FA); [onTap]
/// instead does whatever it is given.
class GlanceTile extends StatelessWidget {
  const GlanceTile({
    super.key,
    required this.icon,
    required this.tone,
    required this.value,
    required this.label,
    required this.detail,
    this.route = '',
    this.onTap,
    this.valueText,
    this.prefix,
    this.suffix,
    this.chip,
    this.progress,
    this.progressColors = const [],
    this.tags = const [],
  });

  final IconData icon;
  final AccentTone tone;
  final int value;
  final String label;
  final String detail;
  final String route;
  final VoidCallback? onTap;

  /// Instead of the counting number, e.g. "—" (not in Juvenile).
  final String? valueText;

  /// Small grey text before ("GH₵") or after ("of 18") the number.
  final String? prefix;
  final String? suffix;

  /// A green pill under the detail ("+17 this week").
  final String? chip;

  /// A bar at the bottom (0 to 1), when given.
  final double? progress;
  final List<Color> progressColors;

  /// Small pills in place of the detail ("U13 9", "U15 6"), MT8.
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colour = tone.solid;
    final small = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: scheme.onSurfaceVariant,
    );
    final textScale = MediaQuery.textScalerOf(context);

    Widget pill(String text, AccentTone t) => Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: t.background(isDark),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: t.foreground(isDark),
        ),
      ),
    );

    // The bottom: the bar, or the pill, or the room they would take, so
    // the tiles in a row line up without being measured
    final Widget bottom = progress != null
        ? SizedBox(
            height: textScale.scale(17),
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Align(
                alignment: Alignment.topCenter,
                child: GrowingBar(
                  fraction: progress!,
                  colors: progressColors,
                  height: 5,
                ),
              ),
            ),
          )
        : chip != null
        ? Padding(
            padding: const EdgeInsets.only(top: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: pill(chip!, AccentTone.green),
            ),
          )
        : SizedBox(height: textScale.scale(17));

    return Semantics(
      button: true,
      label:
          '$label: ${prefix ?? ''} ${valueText ?? value} ${suffix ?? ''}. '
          '$detail',
      excludeSemantics: true,
      child: DashboardCard(
        padding: const EdgeInsets.all(12),
        wash: colour,
        corner: AppIcon(icon, size: 72, color: colour.withValues(alpha: 0.07)),
        onTap: onTap ?? () => context.go(Routes.fromHome(route)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ColourSquare(icon: icon, color: colour),
                const Spacer(),
                const GoArrow(),
              ],
            ),
            const SizedBox(height: 8),
            // A fixed height: a long number shrinks to fit the width
            // without making this tile shorter than the others
            SizedBox(
              height: textScale.scale(22) * 1.2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    if (prefix != null) Text('${prefix!} ', style: small),
                    if (valueText != null)
                      Text(
                        valueText!,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      )
                    else
                      CountUpText(
                        value,
                        format: _thousands,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          height: 1,
                        ),
                      ),
                    if (suffix != null) Text(' ${suffix!}', style: small),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 2),
            FixedLinesText(
              label,
              lines: 2,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            if (tags.isNotEmpty)
              SizedBox(
                height: textScale.scale(10.5) * 1.35 * 2,
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(children: [for (final t in tags) pill(t, tone)]),
                  ),
                ),
              )
            else
              FixedLinesText(
                detail,
                lines: 2,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.35,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            bottom,
          ],
        ),
      ),
    );
  }

  /// 13500 -> '13,500'
  static String _thousands(int n) => cedis(n).replaceFirst('GH₵ ', '');
}
