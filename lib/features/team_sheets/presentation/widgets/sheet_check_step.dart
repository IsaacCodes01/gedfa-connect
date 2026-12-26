import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/match_reports/domain/played_match.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/team_sheets/domain/sheet_roles.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/played_marks.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/kit_preview.dart';

/// The sheet as it will look (3.1c, mockup MS5; on a laptop the right-hand
/// column of MS7, filling in as players are picked): today's kit in the
/// corner, the starting 11 with C / VC / GK, the bench with "usual 17"
/// beside a changed number, and the officials.
class SheetPaper extends StatelessWidget {
  const SheetPaper({
    super.key,
    required this.title,
    required this.subtitle,
    required this.kit,
    required this.starters,
    required this.bench,
    required this.maxBench,
    required this.numbers,
    required this.roles,
    required this.officials,
    this.matchGroup,
    this.showIds = false,
    this.played,
  });

  final String title;
  final String subtitle;
  final Kit kit;
  final List<SheetPlayer> starters;
  final List<SheetPlayer> bench;
  final int maxBench;

  /// Every picked player's number for this match.
  final Map<String, int> numbers;

  /// Fitted to the picks.
  final SheetRoles roles;
  final List<Official> officials;

  /// The match's age group (null in a Division match): a juvenile of
  /// another group gets a pill, "U15" (DJ4).
  final AgeGroup? matchGroup;

  /// The FA's and the match officials' view (3.5c, MC1): each player's ID
  /// ("GE26-0004") instead of the position, to check against the card.
  final bool showIds;

  /// Who starts and who really played (4c2), once the sheet is saved.
  /// Null = no marks.
  final PlayedTeam? played;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant;

    Widget head(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: .5,
          color: muted,
        ),
      ),
    );

    var order = 0;
    Widget line(SheetPlayer p, {required bool starter}) {
      final number = numbers[p.id] ?? p.usual;
      final mark = played?.markOf(p.id, starter: starter);
      final unused = mark != null && played!.isUnused(mark);
      final row = Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            if (mark != null) ...[
              PlayedTick(mark.tick),
              const SizedBox(width: 7),
            ],
            SizedBox(
              width: 30,
              child: Text(
                '$number',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: unused ? FontWeight.w500 : FontWeight.w800,
                ),
              ),
            ),
            Expanded(
              child: Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(p.name, style: const TextStyle(fontSize: 13)),
                  if (p.id == roles.captainId) const _Mark('C', captain: true),
                  if (p.id == roles.viceCaptainId) const _Mark('VC'),
                  if (p.id == roles.goalkeeperId) const _Mark('GK'),
                  if (p.ageGroup case final g? when g != matchGroup)
                    FixtureTag(
                      matchGroup == null ? g.label : '${g.label} ↑',
                      tone: AccentTone.violet,
                    ),
                  if (number != p.usual)
                    FixtureTag('usual ${p.usual}', tone: AccentTone.grey),
                  if (mark != null)
                    for (final m in playedMarks(mark))
                      PopIn(order: order++, child: m),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              showIds ? p.code ?? p.position : p.position,
              style: TextStyle(fontSize: 11.5, color: muted),
            ),
          ],
        ),
      );
      return unused ? Opacity(opacity: .62, child: row) : row;
    }

    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              KitPreview(kit: kit, width: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Divider(height: 12, color: dashboardBorder(context)),
          head(
            'STARTING ${starters.length == 11 ? '11' : '(${starters.length})'}',
          ),
          if (starters.isEmpty)
            Text('Nobody picked yet', style: TextStyle(color: muted)),
          for (final p in starters) line(p, starter: true),
          if (bench.isNotEmpty) ...[
            head('BENCH (${bench.length} of $maxBench)'),
            for (final p in bench) line(p, starter: false),
          ],
          if (officials.isNotEmpty) ...[
            head('OFFICIALS'),
            Text(
              [
                for (final o in officials) '${o.name} (${o.roleText})',
              ].join(' · '),
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
          ],
          if (played case final played?)
            PlayedKey(withEvents: played.hasEvents),
        ],
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.label, {this.captain = false});

  final String label;
  final bool captain;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    decoration: BoxDecoration(
      color: captain
          ? AppColors.ghanaGold
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 9.5,
        fontWeight: FontWeight.w800,
        color: captain ? AppColors.onGold : null,
      ),
    ),
  );
}

/// One line of the checks: green tick, gold info, red problem, grey note.
typedef CheckLine = (AccentTone tone, String text);

/// The checks under the sheet (MS5).
class SheetCheckList extends StatelessWidget {
  const SheetCheckList({super.key, required this.lines});

  final List<CheckLine> lines;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        children: [
          for (final (tone, text) in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    switch (tone) {
                      AccentTone.green => Icons.check_circle,
                      AccentTone.red => Icons.error,
                      _ => Icons.info_outline,
                    },
                    size: 18,
                    color: tone.foreground(isDark),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(text, style: const TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
