import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/notification_bell.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/core/widgets/swipe_cards.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/data/team_home_providers.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/team_home_widgets.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_calendar.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/list_dropdowns.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/match_calendar_card.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/match_card.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/next_match_hero.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/result_card.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/sheet_status.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the team Fixtures.
final _refreshLists = <ProviderOrFamily>[
  myFixturesProvider,
  myTeamSheetsProvider,
  seasonCupsProvider,
  matchOfficialsProvider,
];

/// Team: the Fixtures tab (3.0a; new look MT-j, mockup MT6). Division |
/// Juvenile (and the age pills), the list and matchday dropdowns (MT-f),
/// then Coming up: a swipe pair (the next match | your season) and the
/// matches after it on match cards with Home / Away and the team sheet;
/// Results (MT-g); Postponed and cancelled. The 📅 in the app bar shows the
/// month calendar instead (TDc, unchanged). Tap a match for its details.
class TeamFixturesScreen extends ConsumerStatefulWidget {
  const TeamFixturesScreen({
    super.key,
    this.list = FixtureList.coming,
    this.opened,
  });

  /// The list it opens on (Home › Recent results opens Results, HT4).
  final FixtureList list;

  /// New for every tap on Home, so the list is chosen again.
  final String? opened;

  @override
  ConsumerState<TeamFixturesScreen> createState() => _TeamFixturesScreenState();
}

class _TeamFixturesScreenState extends ConsumerState<TeamFixturesScreen> {
  // Moves matches from "coming up" to "played" and the countdown on
  late final Timer _clock;

  /// List (false) or Calendar (true), TDc; the app-bar icon (MT-j)
  bool _calendar = false;

  /// The list on show (MT-f); it opens on Coming up every time.
  late FixtureList _list = widget.list;

  /// The matchday chosen in the matchday pill; null = all.
  int? _round;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(TeamFixturesScreen old) {
    super.didUpdateWidget(old);
    if (widget.opened != null && widget.opened != old.opened) {
      _list = widget.list;
      _round = null;
      _calendar = false;
    }
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teamId = ref.watch(appUserProvider).value?.teamId ?? '';
    final team = ref.watch(myTeamProvider).value;
    final fixturesAsync = ref.watch(myFixturesProvider);
    final sheets = ref.watch(myTeamSheetsProvider).value ?? const {};
    // The club's own age groups (HT3)
    final groups = team?.ageGroups ?? const <AgeGroup>[];
    final view = ref.watch(matchViewProvider).within(groups);
    final now = DateTime.now();
    final shown = team == null
        ? Competition.division
        : view.shownFor(team.categories);

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Fixtures',
        subtitle: team?.sideName(shown),
        actions: [
          IconButton(
            tooltip: _calendar ? 'List' : 'Calendar',
            onPressed: () => setState(() => _calendar = !_calendar),
            style: _calendar
                ? IconButton.styleFrom(backgroundColor: AppColors.glassWhite)
                : null,
            icon: Icon(
              _calendar
                  ? Icons.view_agenda_rounded
                  : Icons.calendar_month_rounded,
            ),
          ),
          RefreshButton(lists: _refreshLists),
          const NotificationBell(),
        ],
      ),
      body: PullToRefresh(
        lists: _refreshLists,
        child: fixturesAsync.when(
          loading: () => const SkeletonList(message: 'Loading your fixtures…'),
          error: (error, _) => ErrorView(
            message: appErrorMessage(error),
            onRetry: () => ref.invalidate(myFixturesProvider),
          ),
          data: (everything) {
            if (everything.isEmpty) {
              return const EmptyView(
                icon: Icons.calendar_month_outlined,
                title: 'No matches yet',
                message: 'Your matches show here as soon as the FA adds them.',
              );
            }
            // TDc: only the competition (and age group) on the switch
            final allShown = team == null
                ? everything
                : view.filter(everything, team.categories);
            // MT-f: a chosen matchday filters all three lists
            final round = _round;
            final all = [
              for (final f in allShown)
                if (round == null || f.round == round) f,
            ];
            // Still on (kicked off less than 2 hours ago) counts as coming
            final coming = [
              for (final f in all)
                if (f.isScheduled && !f.isPlayed(now)) f,
            ]..sort((a, b) => a.kickoffAt!.compareTo(b.kickoffAt!));
            final played = [
              for (final f in all)
                if (f.isPlayed(now)) f,
            ]..sort((a, b) => b.kickoffAt!.compareTo(a.kickoffAt!));
            final postponed = all.where((f) => f.isPostponed).toList();
            final cancelled = all.where((f) => f.isCancelled).toList();

            final controls = <Widget>[
              if (team != null && team.hasBoth) ...[
                PillSwitch<Competition>(
                  options: const [
                    PillSwitchOption(
                      Competition.division,
                      'Division',
                      icon: AppIcons.teamCrest,
                    ),
                    PillSwitchOption(
                      Competition.juvenile,
                      'Juvenile',
                      icon: Icons.child_care_rounded,
                      color: AppColors.violetInk,
                    ),
                  ],
                  selected: shown,
                  onChanged: (c) {
                    ref.read(matchViewProvider.notifier).setCompetition(c);
                    setState(() => _round = null);
                  },
                ),
                const SizedBox(height: 12),
              ],
              if (shown == Competition.juvenile && groups.length > 1) ...[
                FilterPills<AgeGroup?>(
                  pills: [
                    const FilterPill(null, 'All'),
                    for (final g in groups) FilterPill(g, g.label),
                  ],
                  selected: view.ageGroup,
                  onChanged: (g) {
                    ref.read(matchViewProvider.notifier).setAgeGroup(g);
                    setState(() => _round = null);
                  },
                ),
                const SizedBox(height: 12),
              ],
            ];

            if (_calendar) {
              return ResponsiveCenter(
                maxWidth: 720,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                  children: [
                    ...controls,
                    MatchCalendarCard(
                      key: ValueKey('${shown.name}-${view.ageGroup?.label}'),
                      // The calendar shows every matchday
                      fixtures: allShown,
                      teamId: teamId,
                      cups: {
                        for (final c
                            in ref.watch(seasonCupsProvider).value ?? const [])
                          c.id: c,
                      },
                      startMonth: startMonth(
                        FixtureList.coming.pick(allShown, now).firstOrNull,
                        now,
                      ),
                      onOpen: (f) => context.push(Routes.teamMatch(f.id)),
                    ),
                  ],
                ),
              );
            }

            /// S11d: the main referee's name, which a club may read from
            /// 24 hours before kick-off (the rules too); "named the day
            /// before" until then.
            Widget? refereeLine(Fixture f) {
              if (!f.isScheduled) return null;
              if (!MatchOfficials.clubsMaySee(f, now)) {
                return const RefereeLine.later();
              }
              final officials = ref.watch(matchOfficialsProvider(f.id));
              // Not readable yet (a phone clock a little fast) or loading
              if (!officials.hasValue) return const RefereeLine.later();
              final referee = officials.requireValue[OfficialPlace.referee];
              return referee == null
                  ? const RefereeLine.none()
                  : RefereeLine(referee.name);
            }

            /// One match: the MT4 card with Home / Away and the team sheet.
            Widget card(Fixture f) {
              final home = f.isHome(teamId);
              final sheet = SheetStatus.of(f, sheets[f.id], now);
              final due = sheet.due;
              final today =
                  due != null && formatShortDate(due) == formatShortDate(now);
              return MatchCard(
                fixture: f,
                showOfficials: false,
                showJuvenileRules: true,
                refereeLine: refereeLine(f),
                tag: TonePill(
                  home ? 'HOME' : 'AWAY',
                  home ? PillTone.blue : PillTone.grey,
                ),
                status: switch (sheet.state) {
                  SheetState.saved => const TonePill(
                    'Sheet saved',
                    PillTone.green,
                    icon: Icons.assignment_turned_in_rounded,
                  ),
                  SheetState.locked => const TonePill(
                    'Sheet locked',
                    PillTone.grey,
                    icon: Icons.lock_outline_rounded,
                  ),
                  SheetState.notStarted
                      when due != null && due.difference(now).inDays < 7 =>
                    TonePill(
                      today
                          ? 'Sheet locks ${formatTime(due)}'
                          : 'Sheet due ${formatShortDate(due).substring(0, 3)}',
                      PillTone.gold,
                      icon: Icons.assignment_outlined,
                    ),
                  SheetState.notStarted => const TonePill(
                    'Sheet opens soon',
                    PillTone.grey,
                  ),
                  SheetState.missed => null,
                },
                onTap: () => context.push(Routes.teamMatch(f.id)),
              );
            }

            Widget headed(Fixture f) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MatchdayHeading(
                  title: 'Matchday ${f.round}',
                  dates: formatShortDate(f.kickoffAt!),
                ),
                card(f),
              ],
            );

            // The swipe pair: only on Coming up with every matchday
            final next = _list == FixtureList.coming && round == null
                ? coming.firstOrNull
                : null;
            Widget? pair;
            if (next != null) {
              final kickoff = next.kickoffAt!;
              final today = formatShortDate(kickoff) == formatShortDate(now);
              final officials = today
                  ? ref.watch(matchOfficialsProvider(next.id)).value
                  : null;
              final nextSheet = SheetStatus.of(next, sheets[next.id], now);
              final season = FixtureList.results.pick(allShown, now);
              final rounds = allShown.fold(
                0,
                (m, f) => f.round > m ? f.round : m,
              );
              final group = view.ageGroup;
              pair = SwipeCards(
                children: [
                  NextMatchHero(
                    key: const ValueKey('nextMatch'),
                    fixture: next,
                    teamId: teamId,
                    now: now,
                    sheet: sheets[next.id],
                    officials: officials,
                    onTap: () => context.push(Routes.teamMatch(next.id)),
                    onSheet: switch (nextSheet.state) {
                      SheetState.notStarted || SheetState.saved =>
                        () => context.open(Routes.teamSheet(next.id)),
                      SheetState.locked => () => context.open(
                        Routes.teamSheet(next.id, check: true),
                      ),
                      SheetState.missed => null,
                    },
                    onOfficials: () => context.push(Routes.teamMatch(next.id)),
                  ),
                  SeasonGlanceCard(
                    label: [
                      ?team?.sideName(shown),
                      shown == Competition.division
                          ? 'Division League'
                          : group == null
                          ? 'Juvenile League'
                          : 'Juvenile ${group.label}',
                    ].join(' · '),
                    round: next.round,
                    rounds: rounds,
                    played: season.length,
                    toPlay: allShown
                        .where((f) => f.isScheduled && !f.isPlayed(now))
                        .length,
                    postponed: allShown.where((f) => f.isPostponed).length,
                    last: season.take(3).toList().reversed.toList(),
                    teamId: teamId,
                    violet: shown == Competition.juvenile,
                    onPostponed: () => setState(() => _list = FixtureList.off),
                  ),
                ],
              );
            }

            final empty = switch (_list) {
              FixtureList.coming => coming.isEmpty,
              FixtureList.results => played.isEmpty,
              FixtureList.off => postponed.isEmpty && cancelled.isEmpty,
            };
            return ResponsiveCenter(
              maxWidth: 720,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                children: [
                  ...controls,
                  if (allShown.isEmpty)
                    NoMatchCard(anyMatches: everything.isNotEmpty)
                  else ...[
                    FixtureListDropdowns(
                      list: _list,
                      counts: {
                        FixtureList.coming: coming.length,
                        FixtureList.results: played.length,
                        FixtureList.off: postponed.length + cancelled.length,
                      },
                      onList: (l) => setState(() => _list = l),
                      matchdays: MatchdayChoice.of(allShown, now),
                      round: round,
                      onRound: (r) => setState(() => _round = r),
                    ),
                    const SizedBox(height: 6),
                    if (empty)
                      switch (_list) {
                        FixtureList.coming => ListEmptyArt(
                          title: round == null
                              ? 'Nothing coming up'
                              : 'Nothing coming up on this matchday',
                          message: round == null
                              ? 'All your matches are played. Choose Results '
                                    'to see them.'
                              : 'It has been played. Choose Results to see '
                                    'the score.',
                        ),
                        FixtureList.results => ListEmptyArt(
                          title: round == null
                              ? 'No results yet'
                              : 'No results on this matchday yet',
                          message: round == null
                              ? 'Your played matches show here, newest first.'
                              : "It hasn't been played. Choose Coming up to "
                                    'see your match.',
                        ),
                        FixtureList.off => const ListEmptyArt(
                          allGood: true,
                          title: 'Nothing postponed',
                          message: 'All your matches are on their dates.',
                        ),
                      },
                  ],
                  // Coming up: the swipe pair, then the matches after it
                  if (_list == FixtureList.coming) ...[
                    if (pair != null) ...[
                      pair,
                      if (coming.length > 1) const LineTitle('After that'),
                    ],
                    for (final f in pair == null ? coming : coming.skip(1))
                      headed(f),
                  ],
                  if (_list == FixtureList.off && postponed.isNotEmpty) ...[
                    MatchdayHeading(
                      title: 'Postponed',
                      count: postponed.length,
                    ),
                    for (final f in postponed) card(f),
                  ],
                  if (_list == FixtureList.off && cancelled.isNotEmpty) ...[
                    MatchdayHeading(
                      title: 'Cancelled',
                      count: cancelled.length,
                    ),
                    for (final f in cancelled) card(f),
                  ],
                  // MT-g: the last results as circles, then a card per match
                  if (_list == FixtureList.results && played.isNotEmpty) ...[
                    _FormCard(
                      label: team == null
                          ? shown.label
                          : [
                              team.sideName(shown),
                              shown.label,
                              if (shown == Competition.juvenile)
                                ?view.ageGroup?.label,
                            ].join(' · '),
                      played: FixtureList.results.pick(allShown, now),
                      teamId: teamId,
                    ),
                    for (final f in played) ...[
                      MatchdayHeading(
                        title: 'Matchday ${f.round}',
                        dates: formatShortDate(f.kickoffAt!),
                      ),
                      ResultCard(
                        fixture: f,
                        score: f.result?.counted,
                        teamId: teamId,
                        onTap: () => context.push(Routes.teamMatchResult(f.id)),
                      ),
                    ],
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The team's Results card (MT-g, mockup MT4b): its last five results as
/// W / D / L circles, newest on the right ("?" until the referee sends the
/// report), then played, won, drawn and lost. "To come" is only there while
/// a played match has no score that counts yet.
class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.label,
    required this.played,
    required this.teamId,
  });

  final String label;

  /// Played matches, newest first.
  final List<Fixture> played;
  final String teamId;

  @override
  Widget build(BuildContext context) {
    final last = played.take(5).toList().reversed.toList();
    final marks = [
      for (final f in played) ResultMark.of(f, teamId, f.result?.counted),
    ];
    int count(ResultMark? mark) => marks.where((m) => m == mark).length;
    final toCome = count(null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SummaryCard(
        label: label,
        big: 'Last ${last.length}',
        small: 'newest on the right',
        watermark: AppIcons.teamCrest,
        pill: Row(
          children: [
            for (final f in last) ...[
              ResultCircle(
                mark: ResultMark.of(f, teamId, f.result?.counted),
                size: 26,
                ring: true,
              ),
              const SizedBox(width: 5),
            ],
          ],
        ),
        glass: [
          GlassFact(number: '${played.length}', word: 'played'),
          GlassFact(number: '${count(ResultMark.win)}', word: 'won'),
          GlassFact(number: '${count(ResultMark.draw)}', word: 'drawn'),
          GlassFact(number: '${count(ResultMark.loss)}', word: 'lost'),
          if (toCome > 0)
            GlassFact(number: '$toCome', word: 'to come', gold: true),
        ],
      ),
    );
  }
}
