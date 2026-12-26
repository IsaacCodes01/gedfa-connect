import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/glance_tiles.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/team_home_widgets.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart'
    show shortName;
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:material_symbols_icons/symbols.dart';

/// The team's Home (TDb, redrawn in HT4): the Squad tiles, and the row that
/// opens in place.

/// Squad: Division players (of the squad limit), Juvenile players by age
/// group, Can play in the next match, Not available. Only the tiles the
/// club needs: no Juvenile tile for a Division club. Two in a row on a
/// phone (a last one alone is as wide as the card), all in one row wider.
///
/// "Your position" joins them with the league table (Phase 5).
class TeamGlanceTiles extends StatelessWidget {
  const TeamGlanceTiles({
    super.key,
    required this.glance,
    required this.sides,
    required this.side,
    required this.squad,
    required this.kickoff,
    required this.now,
    required this.maxSquad,
    required this.matchdaySquad,
    required this.minPlayers,
    required this.wide,
    required this.onOpen,
  });

  final SquadGlance glance;
  final List<TeamSide> sides;

  /// The side "Can play" and "Not available" are about, and its players.
  final TeamSide side;
  final SideSquad squad;

  /// Its next match, if any.
  final DateTime? kickoff;
  final DateTime now;
  final int maxSquad;
  final int matchdaySquad;
  final int minPlayers;
  final bool wide;

  /// Opens the Squad on a side; `show` is a `SquadFilter` name.
  final void Function(TeamSide side, {String? show}) onOpen;

  @override
  Widget build(BuildContext context) {
    final g = glance;
    final groups = [for (final s in sides) ?s.ageGroup];
    final ready = SquadReadiness(
      approved: squad.canPlay,
      full: matchdaySquad,
      minimum: minPlayers,
    );
    // With several age groups, say which one the tile is about
    final which = side.ageGroup != null && sides.length > 1
        ? '${side.label} · '
        : '';
    final out = squad.out;

    final tiles = [
      if (sides.any((s) => s.category == Competition.division))
        GlanceTile(
          icon: Symbols.groups_3_rounded,
          tone: AccentTone.blue,
          value: g.division,
          suffix: 'of $maxSquad',
          label: 'Division players',
          progress: maxSquad == 0 ? 0 : g.division / maxSquad,
          progressColors: const [AppColors.deepBlue, AppColors.darkPrimary],
          detail: g.division == 0
              ? 'No players yet'
              : g.divisionApproved == g.division
              ? 'All approved'
              : [
                  '${g.divisionApproved} approved',
                  if (g.divisionWaiting > 0) '${g.divisionWaiting} waiting',
                  if (g.divisionSentBack > 0) '${g.divisionSentBack} sent back',
                ].join(' · '),
          onTap: () => onOpen(const TeamSide.division()),
        ),
      if (groups.isNotEmpty)
        GlanceTile(
          icon: Icons.child_care_rounded,
          tone: AccentTone.violet,
          value: [
            for (final group in groups) g.juvenileByGroup[group] ?? 0,
          ].fold(0, (a, b) => a + b),
          label: 'Juvenile players',
          detail: [
            for (final group in groups)
              '${group.label} ${g.juvenileByGroup[group] ?? 0}',
          ].join(' · '),
          tags: [
            for (final group in groups)
              '${group.label} ${g.juvenileByGroup[group] ?? 0}',
          ],
          onTap: () => onOpen(TeamSide.juvenile(groups.first)),
        ),
      GlanceTile(
        icon: Icons.how_to_reg_rounded,
        tone: ready.canPlay ? AccentTone.green : AccentTone.red,
        value: ready.approved,
        suffix: 'of ${ready.full}',
        label: canPlayLabel(kickoff, now),
        progress: ready.full == 0 ? 0 : ready.approved / ready.full,
        progressColors: ready.canPlay
            ? const [AppColors.ghanaGreen, AppColors.greenGlow]
            : const [AppColors.error, AppColors.redGlow],
        detail:
            '$which${ready.isFull
                ? 'A full matchday squad'
                : ready.canPlay
                ? 'Can play, not a full squad'
                : "Can't play yet: ${ready.missingToPlay} more needed"}',
        onTap: () => onOpen(side, show: 'ready'),
      ),
      GlanceTile(
        icon: Icons.person_off_rounded,
        tone: out.isEmpty ? AccentTone.grey : AccentTone.red,
        value: out.length,
        label: 'Not available',
        detail: out.isEmpty
            ? '${which}Everyone approved can play'
            : which +
                  [
                    for (final o in out.take(2))
                      '${shortName(o.player.fullName)} ${o.word}',
                    if (out.length > 2) '${out.length - 2} more',
                  ].join(', '),
        onTap: () => onOpen(side, show: 'out'),
      ),
    ];

    Widget row(List<Widget> items) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: items[i]),
        ],
      ],
    );

    if (wide) return row(tiles);
    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          row(tiles.sublist(i, (i + 2).clamp(0, tiles.length))),
        ],
      ],
    );
  }
}

/// "2 things wait for the FA", "3 other things can wait": one quiet row
/// that opens in place and shows [rows].
class FoldedRows extends StatefulWidget {
  const FoldedRows({
    super.key,
    required this.icon,
    required this.title,
    required this.rows,
    this.separator = ', ',
  });

  /// Between the short words under the title.
  final String separator;
  final IconData icon;
  final String title;
  final List<TeamNeedRow> rows;

  @override
  State<FoldedRows> createState() => _FoldedRowsState();
}

class _FoldedRowsState extends State<FoldedRows> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final detail = [
      for (final r in widget.rows) r.short,
    ].join(widget.separator);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: DashboardCard(
            onTap: () => setState(() => _open = !_open),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                AccentIcon(icon: widget.icon, tone: AccentTone.grey),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        detail.isEmpty
                            ? ''
                            : detail[0].toUpperCase() + detail.substring(1),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: dashboardMotion(context) ~/ 3,
                  child: Icon(Icons.expand_more_rounded, color: muted),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: dashboardMotion(context) ~/ 3,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TeamNeedsCard(rows: widget.rows),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
