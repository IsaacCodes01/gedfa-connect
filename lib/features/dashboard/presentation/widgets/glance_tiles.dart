import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/dashboard/data/fa_home_providers.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_home.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/suspensions/data/player_suspension_repository.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/features/dashboard/domain/dashboard_stats.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:go_router/go_router.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';

/// League at a glance (2.12b; six tiles since HT6): teams, players
/// approved, fees collected (every FA official sees it), squads ready,
/// match reports approved and suspended players. A tap opens the exact
/// place: only the teams that owe, only the squads that aren't ready.
class GlanceTiles extends ConsumerWidget {
  const GlanceTiles({super.key, required this.stats, required this.perRow});

  final DashboardStats stats;

  /// 2 on a phone, 3 on a tablet, 6 on a laptop.
  final int perRow;

  /// New for every tap, so the same tile works twice.
  static int _taps = 0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = stats;
    final feePercent = s.due == 0 ? 0 : (s.collected * 100 / s.due).round();
    final reports = ref.watch(reportCountsProvider);
    final bans = ref.watch(faBansProvider);
    void go(String Function(int n) route) =>
        context.go(Routes.fromHome(route(++_taps)));

    final tiles = [
      GlanceTile(
        icon: AppIcons.teamCrest,
        tone: AccentTone.blue,
        value: s.teams,
        label: 'Teams',
        detail:
            '${s.bothCompetitions} in both competitions · '
            '${s.suspended} suspended',
        onTap: () => go(Routes.adminTeamsInLeague),
      ),
      GlanceTile(
        icon: AppIcons.players,
        tone: AccentTone.green,
        value: s.approved,
        label: 'Players approved',
        detail: [
          '${s.division} Division',
          '${s.juvenile} Juvenile',
          if (s.approvedThisWeek > 0) '${s.approvedThisWeek} this week',
        ].join(' · '),
        route: Routes.adminPlayers,
      ),
      GlanceTile(
        icon: Icons.account_balance_wallet_rounded,
        tone: AccentTone.gold,
        value: s.collected,
        prefix: 'GH₵',
        label: 'Fees collected',
        progress: s.due == 0 ? 0 : s.collected / s.due,
        progressColors: const [AppColors.tileGold, AppColors.tileGold],
        detail: s.owing == 0
            ? 'Every team has paid ${cedis(Season.fee)}'
            : '$feePercent% · ${s.owing} '
                  '${s.owing == 1 ? 'team still owes' : 'teams still owe'}',
        onTap: () => go(Routes.adminFeesOwing),
      ),
      GlanceTile(
        icon: Icons.fact_check_rounded,
        tone: AccentTone.violet,
        value: s.squadsReady,
        suffix: 'of ${s.divisionTeams}',
        label: 'Squads ready',
        progress: s.divisionTeams == 0 ? 0 : s.squadsReady / s.divisionTeams,
        progressColors: const [AppColors.tileViolet, AppColors.tileViolet],
        detail: s.notReady.isEmpty
            ? '${s.squadSize}+ approved Division players'
            : 'Not yet: ${someNames(s.notReady)}',
        onTap: () => go(Routes.adminSquadsNotReady),
      ),
      GlanceTile(
        icon: Icons.history_edu_rounded,
        tone: AccentTone.blue,
        colour: AppColors.tileTeal,
        value: reports.approved,
        suffix: 'of ${reports.played}',
        label: 'Match reports approved',
        progress: reports.played == 0 ? 0 : reports.approved / reports.played,
        progressColors: const [AppColors.tileTeal, AppColors.tileTeal],
        detail: [
          'Division league',
          if (reports.played == 0)
            'no match played yet'
          else if (reports.toReview + reports.late_ > 0)
            [
              if (reports.toReview > 0) '${reports.toReview} to review',
              if (reports.late_ > 0) '${reports.late_} late',
            ].join(', '),
        ].join(' · '),
        onTap: () => context.open(Routes.adminReports),
      ),
      GlanceTile(
        icon: Icons.gavel_rounded,
        tone: AccentTone.red,
        value: bans.length,
        label: 'Suspended players',
        detail: comeBackLine([
          for (final b in bans.values) b.returnMatch?.kickoffAt,
        ], ref.watch(minuteProvider)),
        onTap: () => context.open(Routes.adminSuspended),
      ),
    ];

    // Every tile has the same fixed parts, so they line up without being
    // measured (no IntrinsicHeight: on web the font loads late)
    final gap = perRow == 2 ? 10.0 : 14.0;
    return Column(
      children: [
        for (var r = 0; r < tiles.length; r += perRow) ...[
          if (r > 0) SizedBox(height: gap),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = r; i < r + perRow; i++) ...[
                if (i > r) SizedBox(width: gap),
                Expanded(child: tiles[i]),
              ],
            ],
          ),
        ],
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
    this.colour,
  });

  /// Instead of the [tone]'s own colour (teal, HT6).
  final Color? colour;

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
    final colour = this.colour ?? tone.solid;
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
