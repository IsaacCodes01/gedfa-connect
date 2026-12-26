import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/match_card_parts.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/renamed_pill.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';

/// The team's Home (TDa, mockup td-team-dashboard TD1–TD3): its cards.

/// A small pill: "in 4 days" (blue), "Postponed" (gold).
class HomeChip extends StatelessWidget {
  const HomeChip(this.text, {super.key, this.tone = AccentTone.blue});

  final String text;
  final AccentTone tone;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: tone.background(isDark),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: tone.foreground(isDark),
        ),
      ),
    );
  }
}

/// The next match of one side (HT4): both crests and the kick-off, both
/// kits (ours in bold), the ground and the team sheet. A tap opens the
/// match. A renamed team keeps its "Previously" pill.
class HomeNextMatchCard extends StatefulWidget {
  const HomeNextMatchCard({
    super.key,
    required this.fixture,
    required this.teamId,
    required this.now,
    required this.onDetails,
    required this.sheetLine,
  });

  final Fixture fixture;
  final String teamId;
  final DateTime now;
  final VoidCallback onDetails;
  final Widget sheetLine;

  @override
  State<HomeNextMatchCard> createState() => _HomeNextMatchCardState();
}

class _HomeNextMatchCardState extends State<HomeNextMatchCard> {
  /// The renamed team whose note is open (JSc2), if any
  String? _openTeamId;

  @override
  Widget build(BuildContext context) {
    final f = widget.fixture;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final kickoff = f.kickoffAt!;
    final home = f.isHome(widget.teamId);
    final renamed = f.renamedSides;
    final open = renamed.where((r) => r.$1.id == _openTeamId).firstOrNull;

    ({Kit kit, String words, bool ours}) kit(
      KitChoice k,
      FixtureSide side,
      bool ours,
    ) => (
      kit: k.kit,
      words: ours ? 'You: ${k.slot.label.toLowerCase()}' : side.name,
      ours: ours,
    );

    return DashboardCard(
      onTap: widget.onDetails,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${f.ageGroup == null ? '' : 'Juvenile '}'
                  '${f.competitionLabel} · Matchday ${f.round}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              HomeChip(countdownLabel(kickoff, widget.now)),
            ],
          ),
          if (renamed.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (s, previous) in renamed)
                    RenamedPill(
                      side: s,
                      previous: previous,
                      open: _openTeamId == s.id,
                      onTap: () => setState(
                        () => _openTeamId = _openTeamId == s.id ? null : s.id,
                      ),
                    ),
                ],
              ),
            ),
          if (open != null)
            RenamedNote(
              side: open.$1,
              previous: open.$2,
              isHome: f.isHome(open.$1.id),
              onClose: () => setState(() => _openTeamId = null),
            ),
          MatchVersus(
            fixture: f,
            big: formatTime(kickoff),
            small: formatShortDate(kickoff),
          ),
          KitPair(
            left: kit(f.kits.home, f.home, home),
            right: kit(f.kits.away, f.away, !home),
            width: bigKitWidth,
            lines: true,
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 18, color: muted),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '${f.venue} · ${home ? 'home' : 'away'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          widget.sheetLine,
        ],
      ),
    );
  }
}

/// No match to show (TD3): the season isn't published yet, or every match
/// of this switch is played.
class NoMatchCard extends StatelessWidget {
  const NoMatchCard({super.key, required this.anyMatches});

  /// The club has matches (all played, or only in the other competition).
  final bool anyMatches;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Row(
        children: [
          const AccentIcon(
            icon: Icons.event_busy_rounded,
            tone: AccentTone.grey,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  anyMatches ? 'No match coming up' : 'No matches yet',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  anyMatches
                      ? 'Your next matches show here when the FA adds them.'
                      : 'The FA has not published the season. Your matches '
                            'show here when it does.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One "Needs you" row, in words.
class TeamNeedRow {
  const TeamNeedRow({
    required this.icon,
    required this.tone,
    required this.label,
    required this.detail,
    required this.onTap,
    this.short = '',
  });

  final IconData icon;
  final AccentTone tone;
  final String label;
  final String detail;
  final VoidCallback onTap;

  /// In a few words, for a closed list ("season fee", "U15 squad"), HT4.
  final String short;
}

/// The team's "Needs you" card (TD1): only what the team must do.
class TeamNeedsCard extends StatelessWidget {
  const TeamNeedsCard({super.key, required this.rows});

  final List<TeamNeedRow> rows;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 12,
                endIndent: 12,
                color: dashboardBorder(context),
              ),
            Semantics(
              button: true,
              label: '${rows[i].label}. ${rows[i].detail}',
              excludeSemantics: true,
              child: InkWell(
                onTap: rows[i].onTap,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      AccentIcon(icon: rows[i].icon, tone: rows[i].tone),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rows[i].label,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              rows[i].detail,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: muted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "All caught up" for a team (TD2).
class TeamCaughtUpCard extends StatelessWidget {
  const TeamCaughtUpCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AccentTone.green.background(isDark),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.task_alt_rounded,
              size: 28,
              color: AccentTone.green.foreground(isDark),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'All caught up',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Nothing waits for you. New things show up here by '
                  'themselves.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
