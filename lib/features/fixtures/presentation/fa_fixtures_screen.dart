import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/notification_bell.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/core/widgets/swipe_cards.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/fixtures/domain/league_glance.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/list_dropdowns.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/match_card.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/result_card.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the FA Fixtures.
final _refreshLists = <ProviderOrFamily>[
  seasonFixturesProvider,
  seasonOfficialsProvider,
];

/// FA: the Fixtures tab (3.0a, mockup F1 and F3). Division | Juvenile,
/// U13 / U15 / U17 pills for juvenile, matches by matchday, then the
/// postponed and cancelled ones. Tap a match to change, postpone or cancel
/// it. "Add a match" for one match at a time.
///
/// MT-d (mockup MT4, MT4e): the pill switch, the league's summary card
/// (on a match day it swipes with a Today card), "Matchday 4" headings with
/// an Officials pill, one card per match, two round buttons at the bottom
/// and the app-bar search (find a team's matches).
class FaFixturesScreen extends ConsumerStatefulWidget {
  const FaFixturesScreen({super.key, this.now});

  /// The time to use (tests); null = the clock.
  final DateTime? now;

  @override
  ConsumerState<FaFixturesScreen> createState() => _FaFixturesScreenState();
}

class _FaFixturesScreenState extends ConsumerState<FaFixturesScreen> {
  Competition _category = Competition.division;

  /// Juvenile only; null = all three age groups.
  AgeGroup? _group;

  bool _searching = false;
  String _search = '';

  /// MT-k: the matches the search finds, for the card under the box.
  /// Filled while the page builds its list (a new list each build).
  var _found = <SearchSuggestion>[];

  /// The list on show (MT-f); it opens on Coming up every time.
  FixtureList _list = FixtureList.coming;

  /// The matchday chosen in the matchday pill; null = all.
  int? _round;

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _search = '';
  });

  /// "postponed ›" opens the Postponed and cancelled list
  void _showPostponed() => setState(() => _list = FixtureList.off);

  void _openRound(Fixture first) => context.open(
    Routes.adminAppointRound(
      first.competitionId,
      first.round,
      ageGroup: first.ageGroup?.label,
    ),
  );

  @override
  Widget build(BuildContext context) {
    _found = [];
    final fixturesAsync = ref.watch(seasonFixturesProvider);
    final officialsAsync = ref.watch(seasonOfficialsProvider);
    final juvenile = _category == Competition.juvenile;

    final viewSwitch = PillSwitch<Competition>(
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
      selected: _category,
      onChanged: (value) => setState(() {
        _category = value;
        _group = null;
        _round = null;
      }),
    );

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Fixtures',
        subtitle: 'Gomoa East District FA',
        actions: [
          SearchToggleButton(open: _searching, onPressed: _toggleSearch),
          // Competitions (3.0c1, C1). Tapping a league there comes back
          // here on that league.
          IconButton(
            tooltip: 'Competitions',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: () async {
              final league = await context.push<Competition>(
                Routes.adminCompetitions,
              );
              if (league != null && mounted) {
                setState(() {
                  _category = league;
                  _group = null;
                  _round = null;
                });
              }
            },
          ),
          RefreshButton(lists: _refreshLists),
          const NotificationBell(),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _Buttons(
        onSeason: () => context.push(
          Uri(
            path: Routes.adminSeason,
            queryParameters: {'category': _category.name},
          ).toString(),
        ),
        onAdd: () => context.push(
          Uri(
            path: Routes.adminNewFixture,
            queryParameters: {
              'category': _category.name,
              'group': ?_group?.label,
            },
          ).toString(),
        ),
      ),
      body: PullToRefresh(
        lists: _refreshLists,
        child: FloatingSearchLayout(
          open: _searching,
          hint: "Find a team's matches",
          onChanged: (value) => setState(() => _search = value),
          onClose: _toggleSearch,
          suggestions: _found,
          noMatchHint: 'No match in this list has that team. Try another list.',
          child: fixturesAsync.when(
            loading: () => const SkeletonList(message: 'Loading fixtures…'),
            error: (error, _) => ErrorView(
              message: appErrorMessage(error),
              onRetry: () => ref.invalidate(seasonFixturesProvider),
            ),
            data: (all) {
              final league = [
                for (final f in all)
                  if (f.category == _category &&
                      (!juvenile || _group == null || f.ageGroup == _group))
                    f,
              ];
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
                children: [
                  ResponsiveCenter(
                    maxWidth: 720,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        viewSwitch,
                        if (juvenile) ...[
                          const SizedBox(height: 12),
                          FilterPills<AgeGroup?>(
                            pills: [
                              const FilterPill(null, 'All'),
                              for (final g in AgeGroup.values)
                                FilterPill(g, g.label),
                            ],
                            selected: _group,
                            onChanged: (g) => setState(() {
                              _group = g;
                              _round = null;
                            }),
                          ),
                        ],
                        const SizedBox(height: 12),
                        ..._content(league, officialsAsync.value),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _content(
    List<Fixture> league,
    Map<String, MatchOfficials>? officials,
  ) {
    final juvenile = _category == Competition.juvenile;
    if (league.isEmpty) {
      return [
        const SizedBox(height: 24),
        EmptyArt(
          icon: Icons.calendar_month_rounded,
          tick: false,
          title: 'No matches yet',
          message:
              'Make the season to draw the whole ${_category.label} League '
              'in one go, or add one match at a time.',
        ),
      ];
    }

    final now = widget.now ?? DateTime.now();
    final glance = LeagueGlance.of(league, officials ?? const {}, now);
    final query = _search.trim();
    final shown = [
      for (final f in league)
        if (matchesSearch(query, [
          f.home.name,
          f.away.name,
          f.home.shortName,
          f.away.shortName,
        ]))
          f,
    ];

    final round = _round;
    final inRound = [
      for (final f in shown)
        if (round == null || f.round == round) f,
    ];
    final counts = {
      for (final l in FixtureList.values)
        l: l.pick([
          for (final f in league)
            if (round == null || f.round == round) f,
        ], now).length,
    };
    final picked = _list.pick(inRound, now);
    if (query.isNotEmpty) {
      _found.addAll([
        for (final f in picked)
          SearchSuggestion(
            title: '${f.home.name} v ${f.away.name}',
            subtitle: [
              'Matchday ${f.round}',
              if (f.kickoffAt case final k?) ...[
                formatShortDate(k),
                formatTime(k),
              ] else
                f.isCancelled ? 'Cancelled' : 'Postponed',
            ].join(' · '),
            leading: FixtureCrest(side: f.home, size: 32),
            onTap: () => context.push(
              _list == FixtureList.results
                  ? Routes.adminMatchResult(f.id)
                  : Routes.adminMatch(f.id),
            ),
          ),
      ]);
    }

    final dropdowns = FixtureListDropdowns(
      list: _list,
      counts: counts,
      onList: (l) => setState(() => _list = l),
      matchdays: MatchdayChoice.of(league, now),
      round: round,
      onRound: (r) => setState(() => _round = r),
    );

    // Coming up opens with the season card; on a match day it swipes with
    // the Today card (MT4e). A chosen matchday shows it only if it is the
    // next one.
    final List<Widget> summary;
    if (_list == FixtureList.coming &&
        (round == null || round == glance.nextRound)) {
      final season = _seasonCard(glance);
      summary = [
        if (glance.isMatchDay && query.isEmpty)
          SwipeCards(children: [season, _todayCard(glance)])
        else
          Padding(padding: const EdgeInsets.only(bottom: 12), child: season),
      ];
    } else if (_list == FixtureList.results) {
      // MT-g: the league's results so far; the reports (4b, 4c)
      final results = FixtureList.results.pick(league, now);
      final played = results.length;
      final sent = results.where((f) => f.result != null).length;
      final toReview = results
          .where((f) => f.result != null && !f.result!.isApproved)
          .length;
      summary = [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: SummaryCard(
            label: '${_category.label} League · results',
            big: '$played played',
            small: 'of ${glance.matches}',
            watermark: Icons.scoreboard_rounded,
            colors: AppColors.resultsGradient,
            glass: [
              GlassFact(number: '${played - sent}', word: 'results to come'),
              GlassFact(number: '$toReview', word: 'to review'),
            ],
          ),
        ),
      ];
    } else {
      summary = const [];
    }

    Widget card(Fixture f) => MatchCard(
      fixture: f,
      officials: officials?[f.id],
      showOfficials: officials != null,
      showJuvenileRules: juvenile,
      query: query,
      // Match details (F5, F6); its ⋯ button manages the match
      onTap: () => context.push(Routes.adminMatch(f.id)),
    );

    // Coming up and Results: by matchday, in the list's order
    final byRound = <int, List<Fixture>>{};
    for (final f in picked) {
      byRound.putIfAbsent(f.round, () => []).add(f);
    }

    final List<Widget> body;
    if (picked.isEmpty) {
      body = [
        // Nothing found: the floating card under the search box says so
        if (query.isNotEmpty)
          const SizedBox.shrink()
        else
          switch (_list) {
            FixtureList.coming => ListEmptyArt(
              title: round == null
                  ? 'Nothing coming up'
                  : 'Nothing coming up on this matchday',
              message: round == null
                  ? 'Every match has been played. Choose Results to see them.'
                  : 'It has been played. Choose Results to see the scores.',
            ),
            FixtureList.results => ListEmptyArt(
              title: round == null
                  ? 'No results yet'
                  : 'No results on this matchday yet',
              message: round == null
                  ? 'Played matches show here, newest first.'
                  : "It hasn't been played. Choose Coming up to see its "
                        'matches.',
            ),
            FixtureList.off => ListEmptyArt(
              allGood: true,
              title: 'Nothing postponed or cancelled',
              message: round == null
                  ? 'Every ${_category.label} match is on its date.'
                  : 'Every match of this matchday is on its date.',
            ),
          },
      ];
    } else if (_list == FixtureList.off) {
      final postponed = picked.where((f) => f.isPostponed).toList();
      final cancelled = picked.where((f) => f.isCancelled).toList();
      body = [
        if (postponed.isNotEmpty) ...[
          MatchdayHeading(title: 'Postponed', count: postponed.length),
          for (final f in postponed) card(f),
        ],
        if (cancelled.isNotEmpty) ...[
          MatchdayHeading(title: 'Cancelled', count: cancelled.length),
          for (final f in cancelled) card(f),
        ],
      ];
    } else {
      body = [
        for (final MapEntry(key: r, value: matches) in byRound.entries) ...[
          MatchdayHeading(
            title: 'Matchday $r',
            dates: matchdayDates(matches),
            // The whole matchday, also while searching
            toSet: officials == null
                ? 0
                : league
                      .where(
                        (f) =>
                            f.round == r &&
                            f.isScheduled &&
                            officialsStateOf(officials[f.id]) !=
                                OfficialsState.set,
                      )
                      .length,
            // MO3 (3.5a): the matchday's officials in one go (Coming up)
            onOfficials: _list == FixtureList.coming
                ? () => _openRound(matches.first)
                : null,
          ),
          for (final f in matches)
            if (_list == FixtureList.results)
              ResultCard(
                fixture: f,
                score: f.result?.counted,
                onTap: () => context.push(Routes.adminMatchResult(f.id)),
              )
            else
              card(f),
        ],
      ];
    }

    return [
      dropdowns,
      const SizedBox(height: 12),
      ...summary,
      if (query.isNotEmpty && picked.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: SearchFoundLine(
            count: picked.length,
            query: query,
            one: 'match with',
            many: 'matches with',
          ),
        ),
      ...body,
    ];
  }

  String get _leagueLabel {
    if (_category == Competition.division) {
      return 'Division League · ${Season.label(Season.current)}';
    }
    final group = _group;
    return group == null
        ? 'Juvenile League · U13 · U15 · U17'
        : 'Juvenile League · ${group.label}';
  }

  Widget _seasonCard(LeagueGlance g) {
    final juvenile = _category == Competition.juvenile;
    final next = g.nextRound;
    final firstNoReferee = g.firstNoReferee;
    return SummaryCard(
      label: _leagueLabel,
      big: next == null ? 'All played' : 'Matchday $next',
      small: next == null ? '${g.lastRound} matchdays' : 'of ${g.lastRound}',
      watermark: Icons.calendar_month_rounded,
      colors: juvenile ? AppColors.violetGradient : null,
      pill: _CardLine(
        icon: Icons.event_outlined,
        text: g.nextDates == null
            ? 'No matches coming up'
            : 'Next up · ${g.nextDates}',
      ),
      glass: [
        GlassFact(number: '${g.matches}', word: 'matches'),
        GlassFact(number: '${g.played}', word: 'played'),
        GlassFact(
          number: '${g.postponed}',
          word: 'postponed',
          arrow: g.postponed > 0,
          onTap: g.postponed > 0 ? _showPostponed : null,
        ),
        GlassFact(
          number: '${g.noReferee}',
          word: 'no referee',
          gold: g.noReferee > 0,
          arrow: true,
          onTap: firstNoReferee == null
              ? null
              : () => _openRound(firstNoReferee),
        ),
      ],
    );
  }

  Widget _todayCard(LeagueGlance g) {
    final juvenile = _category == Competition.juvenile;
    final first = g.firstKickoff!;
    final n = g.today.length;
    final firstNoReferee = g.firstTodayNoReferee;
    return SummaryCard(
      key: const ValueKey('todayCard'),
      labelLead: const LiveDot(),
      label: 'Today · ${formatShortDate(first)} · Matchday ${g.todayRound}',
      big: '$n ${n == 1 ? 'match' : 'matches'}',
      small: 'today',
      watermark: Icons.today_rounded,
      colors: juvenile
          ? AppColors.todayVioletGradient
          : AppColors.todayGradient,
      pill: _CardLine(
        icon: Icons.schedule_rounded,
        text: 'First kick-off ${formatTime(first)}',
      ),
      glass: [
        GlassFact(number: '$n', word: 'to play'),
        GlassFact(
          number: '${g.todayPostponed}',
          word: 'postponed',
          red: g.todayPostponed > 0,
          arrow: g.todayPostponed > 0,
          onTap: g.todayPostponed > 0 ? _showPostponed : null,
        ),
        GlassFact(
          number: '${g.todayNoReferee}',
          word: 'no referee',
          gold: g.todayNoReferee > 0,
          arrow: true,
          onTap: firstNoReferee == null
              ? null
              : () => _openRound(firstNoReferee),
        ),
      ],
    );
  }
}

/// A small line under the big words: "📅 Next up · Sat 9 – Sun 10 Jan".
class _CardLine extends StatelessWidget {
  const _CardLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 15, color: Colors.white70),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ),
    ],
  );
}

/// "Make the season" (white, gold sparkle) and "Add a match" (blue): two
/// round buttons side by side above the tab bar (MT4).
class _Buttons extends StatelessWidget {
  const _Buttons({required this.onSeason, required this.onAdd});

  final VoidCallback onSeason;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    Widget button({
      required String label,
      required IconData icon,
      required Color fill,
      required Color ink,
      required Color iconInk,
      required VoidCallback onTap,
      BorderSide side = BorderSide.none,
    }) => Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          boxShadow: const [
            BoxShadow(
              color: AppColors.trayShadow,
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: fill,
          shape: StadiumBorder(side: side),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 46,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 20, color: iconInk),
                    const SizedBox(width: 6),
                    Flexible(
                      child: OneLine(
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Row(
          children: [
            button(
              label: 'Make the season',
              icon: Icons.auto_awesome,
              fill: scheme.surface,
              ink: scheme.primary,
              iconInk: AppColors.goldDark,
              side: BorderSide(
                color: dark ? AppColors.darkCardBorder : AppColors.cardBorder,
              ),
              onTap: onSeason,
            ),
            const SizedBox(width: 10),
            button(
              label: 'Add a match',
              icon: Icons.add_rounded,
              fill: AppColors.deepBlue,
              ink: Colors.white,
              iconInk: Colors.white,
              onTap: onAdd,
            ),
          ],
        ),
      ),
    );
  }
}
