import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/fa_match_day.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/side_pager.dart';

/// Next matches (HT6): a page for each real date, the soonest first; the
/// red number on a pill = matches with a problem. Two competitions on one
/// date: small pills inside that date.
class NextMatches extends StatelessWidget {
  const NextMatches({super.key, required this.days, required this.now});

  final List<NextDay> days;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    if (days.isEmpty) {
      return DashboardCard(
        padding: const EdgeInsets.all(18),
        child: Text(
          'No match has a date yet. Add matches in Fixtures.',
          style: TextStyle(fontSize: 12.5, color: muted),
        ),
      );
    }
    return SidePager(
      pages: [
        for (final d in days)
          (
            label: formatShortDate(d.date),
            dot: false,
            bad: d.bad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _longDay(d.date),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        inDays(d.date, now),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                InnerPages(
                  pages: [
                    for (final g in d.groups)
                      (
                        label: g.name,
                        dot: false,
                        bad: g.bad,
                        child: _NextCard(group: g, now: now),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// "Wednesday 30 December"
  static String _longDay(DateTime d) {
    final words = formatLongDate(d).replaceFirst(',', '').split(' ');
    return words.take(3).join(' ');
  }
}

class _NextCard extends StatelessWidget {
  const _NextCard({required this.group, required this.now});

  final NextGroup group;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final g = group;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final problems = <String, List<MatchProblem>>{};
    for (final p in g.problems) {
      (problems[p.fixture.id] ??= []).add(p);
    }
    const shown = 4;

    Widget meter(String label, int? n, int of, Color colour) => Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(62),
            child: Text(label, style: const TextStyle(fontSize: 12.5)),
          ),
          Expanded(
            child: GrowingBar(
              fraction: n == null || of == 0 ? 0 : n / of,
              colors: [colour, colour],
              height: 8,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            n == null ? 'not loaded' : '$n of $of',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );

    return DashboardCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  g.title,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AccentTone.blue.background(dark),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  g.times,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AccentTone.blue.foreground(dark),
                  ),
                ),
              ),
            ],
          ),
          meter(
            'Officials',
            g.officialsReady,
            g.matches.length,
            dark ? AppColors.darkPrimary : AppColors.deepBlue,
          ),
          meter(
            'Sheets',
            g.sheets,
            g.matches.length * 2,
            dark ? AppColors.darkGreen : AppColors.greenInk,
          ),
          if (problems.isNotEmpty) const SizedBox(height: 12),
          for (final (i, list) in problems.values.take(shown).indexed) ...[
            if (i > 0) const SizedBox(height: 4),
            _ProblemRow(problems: list, now: now),
          ],
          if (problems.length > shown)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
              child: Text(
                'and ${matchCount(problems.length - shown)} more',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => context.open(
              Routes.adminAppointRound(
                g.first.competitionId,
                g.first.round,
                ageGroup: g.first.ageGroup?.label,
              ),
            ),
            icon: const Icon(Icons.person_add_rounded, size: 20),
            label: OneLine(
              Text(g.bad > 0 ? 'Appoint officials' : 'See the officials'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProblemRow extends StatelessWidget {
  const _ProblemRow({required this.problems, required this.now});

  final List<MatchProblem> problems;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final f = problems.first.fixture;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tone = problems.every((p) => p.isMinor)
        ? AccentTone.gold
        : AccentTone.red;
    return Material(
      color: tone.background(dark),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.open(Routes.adminMatch(f.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              CrestPair(fixture: f),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${f.home.shortName} v ${f.away.shortName}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    for (final p in problems)
                      Text(
                        p.text(now),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: tone.foreground(dark),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Coming up, on a match day (HT6): one row for each of the next dates.
class ComingUpRows extends StatelessWidget {
  const ComingUpRows({super.key, required this.days});

  final List<NextDay> days;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Column(
        children: [
          for (final (i, d) in days.indexed) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 12,
                endIndent: 12,
                color: dashboardBorder(context),
              ),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => d.groups.length == 1
                  ? context.open(
                      Routes.adminAppointRound(
                        d.groups.single.first.competitionId,
                        d.groups.single.first.round,
                        ageGroup: d.groups.single.first.ageGroup?.label,
                      ),
                    )
                  : context.open(Routes.adminFixtures),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 6, 11),
                child: Row(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 46),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatDayMonth(d.date),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            formatShortDate(d.date).split(' ').first,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [for (final g in d.groups) g.name].join(', '),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            d.line,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
