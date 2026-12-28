import 'package:flutter/material.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/fa_match_day.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_waiting.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

/// "Needs you" (2.12a; HT6): one row for each kind of thing waiting for the
/// FA, with a gold number. A row with 0 is left out. Late match reports
/// come first, with Call; what can wait (screening, team changes,
/// corrections) is folded into one row. Tapping a row opens the screen
/// where it is decided.
class NeedsYouCard extends ConsumerStatefulWidget {
  const NeedsYouCard({super.key, required this.waiting});

  final FaWaiting waiting;

  @override
  ConsumerState<NeedsYouCard> createState() => _NeedsYouCardState();
}

class _NeedsYouCardState extends ConsumerState<NeedsYouCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final waiting = widget.waiting;
    final now = ref.watch(minuteProvider);
    final next = ref.watch(upcomingScreeningsProvider).value?.firstOrNull;
    final matches = {
      if (waiting.reportsToReview.isNotEmpty ||
          waiting.reportsToRead.isNotEmpty)
        for (final f in ref.watch(seasonFixturesProvider).value ?? const [])
          f.id: f,
    };

    final toRead = waiting.reportsToRead;
    final poor = [
      for (final r in toRead)
        if (matches[r.fixtureId] case final f?)
          if (r.sent.form(f).poor.isNotEmpty) f,
    ].length;
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final lateCom = waiting.lateCommissioners;
    final late_ = waiting.lateReports, review = waiting.reportsToReview;
    final oldest = review.isEmpty ? null : matches[review.first.fixtureId];
    final rows = [
      if (late_.isNotEmpty)
        _Need(
          icon: Icons.assignment_late_rounded,
          tone: AccentTone.red,
          label: late_.length == 1
              ? '1 match report is late'
              : '${late_.length} match reports are late',
          detail:
              '${late_.length == 1 ? '' : 'First: '}${late_.first.match} · '
              '${late_.first.person.name}, ${late_.first.left(now)}',
          count: late_.length,
          route: late_.length == 1
              ? Routes.adminMatch(late_.first.fixture.id)
              : Routes.adminReports,
          end: late_.length == 1
              ? CallPersonButton(person: late_.first.person, small: true)
              : null,
        ),
      if (lateCom.isNotEmpty)
        _Need(
          icon: Icons.content_paste_off_rounded,
          tone: AccentTone.red,
          label: lateCom.length == 1
              ? "1 commissioner's report is late"
              : "${lateCom.length} commissioner's reports are late",
          detail:
              '${lateCom.length == 1 ? '' : 'First: '}${lateCom.first.match} · '
              '${lateCom.first.person.uid == uid ? 'you' : lateCom.first.person.name}, '
              '${lateCom.first.left(now)}',
          count: lateCom.length,
          route: lateCom.length == 1
              ? Routes.adminReportReview(
                  lateCom.first.fixture.id,
                  commissioner: true,
                )
              : Routes.adminReports,
          end: lateCom.length == 1 && lateCom.first.person.uid != uid
              ? CallPersonButton(person: lateCom.first.person, small: true)
              : null,
        ),
      if (waiting.latePhotos case final photos when photos.isNotEmpty)
        _Need(
          icon: Icons.no_photography_rounded,
          tone: AccentTone.red,
          label: photos.length == 1
              ? '1 group photo is late'
              : '${photos.length} group photos are late',
          detail:
              '${photos.length == 1 ? '' : 'First: '}${photos.first.match} · '
              '${photos.first.who}, ${photos.first.left(now)}',
          count: photos.length,
          route: photos.length == 1
              ? Routes.adminMatch(photos.first.fixture.id)
              : Routes.adminReports,
          end: photos.length == 1 && photos.first.commissioner.uid != uid
              ? CallPersonButton(person: photos.first.commissioner, small: true)
              : null,
        ),
      if (review.isNotEmpty)
        _Need(
          icon: Icons.fact_check_rounded,
          tone: AccentTone.blue,
          label: 'Match reports to review',
          detail: oldest == null
              ? 'Signed by the referees'
              : '${review.length == 1 ? '' : 'Oldest: '}'
                    '${oldest.home.shortName} v ${oldest.away.shortName}, '
                    '${sentWhen(review.first.sentAt, now)}',
          count: review.length,
          route: review.length == 1
              ? Routes.adminReportReview(review.first.fixtureId)
              : Routes.adminReports,
        ),
      if (toRead.isNotEmpty)
        _Need(
          icon: Icons.description_rounded,
          tone: AccentTone.blue,
          label: "Commissioner's reports to read",
          detail: poor == 0
              ? 'Nothing poor in ${toRead.length == 1 ? 'it' : 'them'}'
              : '$poor ${poor == 1 ? 'has' : 'have'} something poor',
          count: toRead.length,
          route: toRead.length == 1
              ? Routes.adminReportReview(
                  toRead.first.fixtureId,
                  commissioner: true,
                )
              : Routes.adminReports,
        ),
      if (waiting.newTeams > 0)
        _Need(
          icon: AppIcons.teamCrest,
          tone: AccentTone.blue,
          label: 'New teams',
          detail: 'Registration requests to review',
          count: waiting.newTeams,
          route: Routes.admin,
        ),
      if (waiting.players > 0)
        _Need(
          icon: Icons.how_to_reg_rounded,
          tone: AccentTone.green,
          label: 'Players to approve',
          detail: waitedLine(waiting.oldestPlayer, now),
          count: waiting.players,
          route: Routes.adminPlayers,
        ),
      if (waiting.payments > 0)
        _Need(
          icon: Icons.payments_rounded,
          tone: AccentTone.green,
          label: 'Payments to confirm',
          detail:
              '${cedis(waiting.paymentAmount)} from ${waiting.paymentTeams} '
              '${waiting.paymentTeams == 1 ? 'team' : 'teams'}',
          count: waiting.payments,
          route: Routes.adminFees,
        ),
    ];
    final later = [
      if (waiting.screening > 0)
        _Need(
          icon: Icons.child_care_rounded,
          tone: AccentTone.gold,
          label: 'Waiting for screening',
          short: 'screening',
          detail: next == null
              ? 'No screening day planned yet'
              : 'Next screening day: ${next.dateText}, ${next.venue}',
          count: waiting.screening,
          route: Routes.adminScreening,
        ),
      if (waiting.teamChanges > 0)
        _Need(
          icon: Icons.edit_note_rounded,
          tone: AccentTone.blue,
          label: 'Team changes',
          short: 'team changes',
          detail: 'Name, short name, logo, competition',
          count: waiting.teamChanges,
          route: Routes.adminChanges,
        ),
      if (waiting.correctionsBack > 0)
        _Need(
          icon: Icons.assignment_return_rounded,
          tone: AccentTone.red,
          label: 'Corrections sent back',
          short: 'corrections',
          detail: 'Teams that fixed what you asked',
          count: waiting.correctionsBack,
          route: Routes.adminChanges,
        ),
    ];
    // One kind alone, or nothing above it: no reason to hide it
    final fold = later.length > 1 && rows.isNotEmpty;

    final children = [
      for (final n in rows) _NeedRow(need: n),
      if (fold)
        _FoldRow(
          open: _open,
          count: later.fold(0, (sum, n) => sum + n.count),
          detail: [for (final n in later) '${n.short} ${n.count}'].join(' · '),
          onTap: () => setState(() => _open = !_open),
        ),
      if (!fold || _open)
        for (final n in later) _NeedRow(need: n),
    ];
    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 12,
                endIndent: 12,
                color: dashboardBorder(context),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// "11 more can wait": a tap shows them under it.
class _FoldRow extends StatelessWidget {
  const _FoldRow({
    required this.open,
    required this.count,
    required this.detail,
    required this.onTap,
  });

  final bool open;
  final int count;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              AccentIcon(
                icon: open
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                tone: AccentTone.grey,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count more can wait',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      detail[0].toUpperCase() + detail.substring(1),
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ],
                ),
              ),
              Icon(
                open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                color: muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown instead of [NeedsYouCard] when nothing is waiting.
class AllCaughtUpCard extends StatelessWidget {
  const AllCaughtUpCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AccentTone.green.background(isDark),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.task_alt_rounded,
              size: 30,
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
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Nothing is waiting for the FA right now.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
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

class _Need {
  const _Need({
    required this.icon,
    required this.tone,
    required this.label,
    required this.detail,
    required this.count,
    required this.route,
    this.short = '',
    this.end,
  });

  /// In the folded row ("team changes").
  final String short;

  /// Instead of the number: Call.
  final Widget? end;

  final IconData icon;
  final AccentTone tone;
  final String label;
  final String detail;
  final int count;
  final String route;
}

class _NeedRow extends StatelessWidget {
  const _NeedRow({required this.need});

  final _Need need;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: need.end == null ? '${need.label}, ${need.count} waiting' : null,
      excludeSemantics: need.end == null,
      child: InkWell(
        // Tabs and More pages: go, and from=home gives them a back arrow
        // to Home. The match pages lie on top.
        onTap: () => need.route.startsWith('${Routes.adminFixtures}/')
            ? context.open(need.route)
            : context.go(Routes.fromHome(need.route)),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              AccentIcon(icon: need.icon, tone: need.tone),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      need.label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      need.detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (need.end case final end?)
                end
              else ...[
                Container(
                  constraints: const BoxConstraints(minWidth: 30),
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.ghanaGold,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    need.count > 99 ? '99+' : '${need.count}',
                    style: const TextStyle(
                      color: AppColors.onGold,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
