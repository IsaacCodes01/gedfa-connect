import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/cup.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/league_glance.dart';
import 'package:gedfa_connect/features/fixtures/domain/postpone_job.dart';
import 'package:gedfa_connect/features/fixtures/domain/postpone_plan.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/postpone_dialog.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/screening/presentation/widgets/date_block.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:go_router/go_router.dart';

/// FA: Competitions (3.0c1, mockup C1), from the Fixtures tab. The two
/// leagues, then the season's cups and galas, each with what the FA does
/// next. Tapping a league goes back to the Fixtures tab on it; its ⋯
/// postpones it (3.0c1c, mockup C11).
///
/// MT-e (mockup MT4, Competitions): a summary card (competitions this
/// season; leagues, cups, gala, light-gold "to draw"), one card per league
/// with a matchday progress bar and tags, the cups and galas in one card
/// (a Gala shows its day), a light-gold card for a postpone that stopped,
/// and "New cup or Gala" as a floating button.
class CompetitionsScreen extends ConsumerWidget {
  const CompetitionsScreen({super.key, this.now});

  /// The time to use (tests); null = the clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixtures = ref.watch(seasonFixturesProvider).value ?? const [];
    final cupsAsync = ref.watch(seasonCupsProvider);
    final cups = cupsAsync.value ?? const <Cup>[];
    // Postpones that stopped (3.0c1d, C13)
    final jobs = ref.watch(postponeJobsProvider).value ?? const {};
    PostponeJob? jobOf(Competition category) =>
        jobs[Fixture.leagueId(Season.current, category)];
    final time = now ?? DateTime.now();

    final galas = cups.where((c) => c.isGala).length;
    final toDraw = cups.where((c) => c.stage == CupStage.notDrawn).length;
    final total = Competition.values.length + cups.length;

    Widget league(Competition category, IconData icon, Color colour) =>
        _LeagueCard(
          category: category,
          icon: icon,
          colour: colour,
          fixtures: fixtures,
          job: jobOf(category),
          now: time,
          onTap: () => context.pop(category),
          onMore: () =>
              _leagueMenu(context, ref, fixtures, category, jobOf(category)),
        );

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Competitions',
        subtitle: 'Season ${Season.label(Season.current)}',
        leading: const BackButton(),
      ),
      floatingActionButton: PageFab(
        icon: Icons.add_rounded,
        label: 'New cup or Gala',
        onPressed: () => context.push(Routes.adminNewCup),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          ResponsiveCenter(
            maxWidth: 720,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SummaryCard(
                  label: 'Season ${Season.label(Season.current)}',
                  big: '$total ${total == 1 ? 'competition' : 'competitions'}',
                  small: 'this season',
                  watermark: Icons.emoji_events_rounded,
                  glass: [
                    GlassFact(
                      number: '${Competition.values.length}',
                      word: 'leagues',
                    ),
                    GlassFact(
                      number: '${cups.length - galas}',
                      word: (cups.length - galas) == 1 ? 'cup' : 'cups',
                    ),
                    GlassFact(number: '$galas', word: 'gala'),
                    if (cups.isNotEmpty)
                      GlassFact(
                        number: '$toDraw',
                        word: 'to draw',
                        gold: toDraw > 0,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final job in jobs.values) ...[
                  _StoppedCard(job: job),
                  const SizedBox(height: 14),
                ],
                const LineTitle('Leagues'),
                league(
                  Competition.division,
                  Icons.format_list_numbered_rounded,
                  AppColors.tileTeal,
                ),
                const SizedBox(height: 10),
                league(
                  Competition.juvenile,
                  Icons.child_care_rounded,
                  AppColors.violetInk,
                ),
                const SizedBox(height: 16),
                const LineTitle('Cups and Gala'),
                ...cupsAsync.when(
                  loading: () => const [
                    LoadingView(message: 'Loading competitions…'),
                  ],
                  error: (error, _) => [
                    ErrorView(
                      message: appErrorMessage(error),
                      onRetry: () => ref.invalidate(seasonCupsProvider),
                    ),
                  ],
                  data: (cups) => [
                    if (cups.isEmpty)
                      const EmptyArt(
                        icon: Icons.emoji_events_rounded,
                        tick: false,
                        title: 'No cups or Gala yet',
                        message:
                            'Make a knockout cup or a one-day Gala with the '
                            'button below.',
                      )
                    else ...[
                      DashboardCard(
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Column(
                            children: [
                              for (final (i, cup) in cups.indexed) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    color: dashboardBorder(context),
                                  ),
                                _CupRow(
                                  cup: cup,
                                  // The cup's page (3.0c1b, C7)
                                  onTap: () =>
                                      context.push(Routes.adminCup(cup.id)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          'The gold tag says what the FA does next: draw the '
                          'next round, or mark who went through.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A league's teams and whether it is played home and away (C1).
({int teams, bool twice}) _leagueSize(List<Fixture> league) {
  final teams = {
    for (final f in league) ...[f.home.id, f.away.id],
  };
  final pairs = {for (final f in league) '${f.home.id}>${f.away.id}'};
  final twice = league.any((f) => pairs.contains('${f.away.id}>${f.home.id}'));
  return (teams: teams.length, twice: twice);
}

/// One league as a card (MT-e): a solid square, the name, "10 teams · home
/// and away" and the ⋯ (Postpone); a green bar "Matchday 4 of 18" with how
/// far the season is; tags for the next day and postponed matches (and the
/// age groups for Juvenile). No matches yet: "Make the season".
class _LeagueCard extends StatelessWidget {
  const _LeagueCard({
    required this.category,
    required this.icon,
    required this.colour,
    required this.fixtures,
    required this.job,
    required this.now,
    required this.onTap,
    required this.onMore,
  });

  final Competition category;
  final IconData icon;
  final Color colour;
  final List<Fixture> fixtures;
  final PostponeJob? job;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant);
    final juvenile = category == Competition.juvenile;
    final league = [
      for (final f in fixtures)
        if (f.competitionId == Fixture.leagueId(Season.current, category) &&
            !f.isCancelled)
          f,
    ];
    final job = this.job;

    final String subtitle;
    final List<Widget> below;
    if (league.isEmpty) {
      subtitle = 'No matches yet';
      below = [
        const SizedBox(height: 10),
        const Align(
          alignment: Alignment.centerLeft,
          child: _NextStep(icon: Icons.auto_awesome, label: 'Make the season'),
        ),
      ];
    } else {
      final size = _leagueSize(league);
      final g = LeagueGlance.of(league, const {}, now);
      final next = g.nextRound;
      final last = g.lastRound;
      final done = next == null ? last : next - 1;
      final share = last == 0 ? 0.0 : done / last;
      final local = now.toLocal();
      final today = DateTime(local.year, local.month, local.day);
      final nextDay = [
        for (final f in league)
          if (f.isScheduled &&
              f.kickoffAt != null &&
              !f.kickoffAt!.toLocal().isBefore(today))
            f.kickoffAt!,
      ]..sort();
      subtitle = [
        juvenile
            ? '${size.teams} clubs'
            : '${size.teams} teams${size.twice ? ' · home and away' : ''}',
        if (job != null)
          'postponing: ${job.movedCount} of ${job.moves.length} moved',
      ].join(' · ');
      below = [
        const SizedBox(height: 12),
        Row(
          children: [
            Text.rich(
              next == null
                  ? TextSpan(text: 'All $last matchdays played')
                  : TextSpan(
                      text: 'Matchday ',
                      children: [
                        TextSpan(
                          text: '$next',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                        TextSpan(text: ' of $last'),
                      ],
                    ),
              style: muted.copyWith(fontSize: 11),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: share,
                  minHeight: 6,
                  color: dark ? AppColors.darkGreen : AppColors.greenInk,
                  backgroundColor: dashboardTrack(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${(share * 100).round()}%',
              style: muted.copyWith(fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (juvenile)
              // The age groups that have matches
              for (final group in AgeGroup.values)
                if (league.any((f) => f.ageGroup == group))
                  TonePill(group.label, PillTone.violet),
            if (nextDay.isNotEmpty)
              TonePill(
                'Next: ${formatShortDate(nextDay.first)}',
                PillTone.grey,
              ),
            if (g.postponed > 0)
              TonePill('${g.postponed} postponed', PillTone.red),
          ],
        ),
      ];
    }

    return EdgeCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ColourSquare(icon: icon, color: colour, size: 40, glow: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${category.label} League',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(subtitle, style: muted),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // The ⋯ (C11): Postpone
              Material(
                color: dashboardTrack(context),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: IconButton(
                  tooltip: 'More',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 34,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                  onPressed: onMore,
                ),
              ),
            ],
          ),
          ...below,
        ],
      ),
    );
  }
}

/// A light-gold tag that says what the FA does next ("Draw", "Make the
/// season").
class _NextStep extends StatelessWidget {
  const _NextStep({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (bg, ink) = dark
        ? (AppColors.darkPendingBg, AppColors.darkPendingText)
        : (AppColors.goldBg, AppColors.pendingText);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: ink),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// A cup or Gala in the list (MT-e): a solid square (a Gala: its day as a
/// green calendar block), the name, what it is, and the gold "Draw".
class _CupRow extends StatelessWidget {
  const _CupRow({required this.cup, required this.onTap});

  final Cup cup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, colour) = switch (cup) {
      Cup(who: CupWho.open) => (Icons.public_rounded, AppColors.deepBlue),
      Cup(who: CupWho.juvenile) => (
        Icons.sports_soccer_rounded,
        AppColors.violetInk,
      ),
      _ => (Icons.emoji_events_rounded, AppColors.goldDark),
    };
    final gala = cup.gala;
    final parts = [
      if (cup.who == CupWho.open)
        'Open · Division and ${cup.ageGroup?.label ?? 'juvenile'} sides'
      else if (cup.isGala)
        cup.kind.label
      else
        switch (cup.format) {
          CupFormat.knockout => 'Knockout',
          CupFormat.groups => 'Groups, then knockout',
        },
      '${cup.entries.length} teams',
      ?gala?.ground,
      if (!cup.isGala && cup.stage == CupStage.notDrawn) 'not drawn yet',
    ];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            if (gala != null)
              DateBlock(
                day: gala.firstDay,
                compact: true,
                colour: AppColors.greenInk,
                line: AppColors.callLine,
              )
            else
              ColourSquare(icon: icon, color: colour, size: 40, glow: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cup.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    parts.join(' · '),
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (cup.stage == CupStage.notDrawn)
              const _NextStep(icon: Icons.shuffle_rounded, label: 'Draw')
            else
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// The ⋯ on a league (C11): Postpone, while matches are left to play and
/// no postpone of it is unfinished (C14).
void _leagueMenu(
  BuildContext context,
  WidgetRef ref,
  List<Fixture> all,
  Competition category,
  PostponeJob? job,
) {
  final league = [
    for (final f in all)
      if (f.competitionId == Fixture.leagueId(Season.current, category)) f,
  ];
  final plan = job == null ? PostponePlan.of(league, DateTime.now()) : null;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ListTile(
        leading: const Icon(Icons.event_repeat),
        title: const Text(
          'Postpone',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          job != null
              ? 'Finish the postpone that stopped first'
              : plan == null
              ? 'No matches left to move'
              : 'Every matchday not played yet moves; the clubs are told',
        ),
        enabled: plan != null,
        onTap: () {
          Navigator.pop(sheet);
          if (plan != null) _postponeLeague(context, ref, category, plan);
        },
      ),
    ),
  );
}

/// "Postpone the Division League?" (C11): the job is saved first (3.0c1d),
/// then the matches move.
Future<void> _postponeLeague(
  BuildContext context,
  WidgetRef ref,
  Competition category,
  PostponePlan plan,
) async {
  final name = '${category.label} League';
  final clubs = {
    for (final f in plan.moving) ...[f.home.id, f.away.id],
  };
  final choice = await showPostponeDialog(
    context,
    title: 'Postpone the $name?',
    message:
        'Every matchday not played yet moves by the same number of days, '
        'weeks off included. All ${clubs.length} clubs are told.',
    fieldLabel: 'Matchday ${plan.first.round}',
    from: plan.first.kickoffAt!,
    lastFrom: plan.last.kickoffAt!,
    lastWhat: 'The last matchday',
  );
  if (choice == null || !context.mounted) return;
  final me = ref.read(authRepositoryProvider).currentUser;
  if (me == null) return;
  final PostponeJob job;
  try {
    job = await ref
        .read(fixtureRepositoryProvider)
        .startPostpone(
          plan.movedTo(choice.newDay),
          competitionName: name,
          reason: choice.reason,
          by: me,
        );
  } catch (error) {
    if (context.mounted) AppToast.error(context, appErrorMessage(error));
    return;
  }
  if (context.mounted) await _runPostpone(context, ref, job, starting: true);
}

/// Moves the matches of [job] not moved yet, with a progress bar
/// ("Postponing…", or "Finishing…" from Finish, C15). If it stops: Try
/// again now, or Later from Competitions (C12). Nothing moves twice.
Future<void> _runPostpone(
  BuildContext context,
  WidgetRef ref,
  PostponeJob job, {
  bool starting = false,
}) async {
  final me = ref.read(authRepositoryProvider).currentUser;
  if (me == null) return;
  final repository = ref.read(fixtureRepositoryProvider);
  final progress = ValueNotifier<(int, int)>((
    job.movedCount,
    job.moves.length,
  ));
  var current = job;
  try {
    while (true) {
      if (!context.mounted) return;
      try {
        // S2 (M2): the sheet with the progress bar
        await SendingSheet.run(
          context,
          title: starting ? 'Postponing…' : 'Finishing…',
          unit: 'Match',
          start: SendingProgress(progress.value.$1, progress.value.$2),
          task: (onProgress) => repository.finishPostpone(
            current,
            by: me,
            onProgress: (done, total) {
              progress.value = (done, total);
              onProgress(done, total);
            },
          ),
        );
        if (context.mounted) {
          AppToast.success(
            context,
            '${job.name} postponed ${laterLabel(job.days)}. Every club was '
            'told.',
          );
        }
        return;
      } catch (error) {
        if (!context.mounted) return;
        final (done, total) = progress.value;
        final again = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text('It stopped at $done of $total'),
            content: Text(
              '${appErrorMessage(error)} The $done matches already moved stay '
              'moved. Try again now, or finish it later from Competitions '
              '(on any phone or laptop): nothing moves twice.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Later'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Try again'),
              ),
            ],
          ),
        );
        if (again != true) return;
        // The job as saved now: what is already ticked off
        current =
            ref.read(postponeJobsProvider).value?[job.competitionId] ?? current;
      }
    }
  } finally {
    progress.dispose();
  }
}

/// "Division League postpone stopped", with Finish (3.0c1d, C13; MT-e:
/// light gold, a gold bar and a blue Finish pill).
class _StoppedCard extends ConsumerWidget {
  const _StoppedCard({required this.job});

  final PostponeJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final ink = dark ? AppColors.darkPendingText : AppColors.goldDark;
    final total = job.moves.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkPendingBg : AppColors.goldBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark ? AppColors.darkGoldLine : AppColors.goldLine,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.pause_circle_rounded, color: ink),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${job.name} postpone stopped',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${job.movedCount} of $total matches moved '
            '${laterLabel(job.days)} · started by ${job.byName}. The rest '
            "still have their old dates, and the clubs aren't told yet.",
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : job.movedCount / total,
              minHeight: 6,
              color: ink,
              backgroundColor: ink.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 36),
              backgroundColor: AppColors.deepBlue,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            onPressed: () => _runPostpone(context, ref, job),
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text(
              'Finish',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
