import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/dashboard/data/fa_home_providers.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/fa_match_day.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/fa_next_matches.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/home_search.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/features/dashboard/data/dashboard_providers.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_header.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/glance_tiles.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/needs_you_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/player_charts.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/season_stats_card.dart';
import 'package:go_router/go_router.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/live_note.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/teams/data/correction_request_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the FA Home.
final _refreshLists = <ProviderOrFamily>[
  allPlayersProvider,
  allTeamsProvider,
  seasonTotalsProvider,
  allCorrectionRequestsProvider,
  allTeamChangesProvider,
  allTeamRequestsProvider,
  waitingPaymentsProvider,
  seasonFixturesProvider,
  seasonOfficialsProvider,
  reportsToReviewProvider,
  approvedReportsProvider,
];

/// FA: the Home tab, the first screen after signing in (2.12; new in HT6,
/// mockup ht-home-screens).
///
/// - Another day: Needs you, Next matches (a page for each date), League at
///   a glance, Players, Season stats.
/// - Match day: three numbers in the header, then Today with the problems
///   on top (Call, Remind, Replace), Coming up, and the rest under it.
/// - A search over teams, players and matches: an icon on a phone, a box on
///   a laptop (Ctrl K).
///
/// Every number is live.
class FaDashboardScreen extends ConsumerStatefulWidget {
  const FaDashboardScreen({super.key});

  @override
  ConsumerState<FaDashboardScreen> createState() => _FaDashboardScreenState();
}

class _FaDashboardScreenState extends ConsumerState<FaDashboardScreen> {
  final _scroll = ScrollController();
  bool _searching = false;
  bool _showing = true;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // False while another tab is showing
    _showing = TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _scroll.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (!mounted || !_showing) return false;
    if (_searching &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _close();
      return true;
    }
    if (!isSearchKey(event)) return false;
    // A page lies on top (a match, a player): not here
    final at = GoRouter.maybeOf(context)?.state.uri.path;
    if (at != null && at != Routes.adminHome) return false;
    _openSearch();
    return true;
  }

  void _openSearch() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _searching = true);
  }

  void _close() => setState(() => _searching = false);

  void _openFound(String route) {
    _close();
    context.open(route);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = screenSizeOf(context) != ScreenSize.compact;
    final laptop = screenSizeOf(context) == ScreenSize.expanded;
    // Three columns need room beside the rail
    final three = width >= 1000;
    final now = ref.watch(minuteProvider);
    final waitingAsync = ref.watch(faWaitingProvider);
    final statsAsync = ref.watch(dashboardStatsProvider);
    final matchesAsync = ref.watch(faMatchesProvider);
    final matches = matchesAsync.value ?? const FaMatches();
    final matchDay = matches.isMatchDay;

    void fixtures() => context.open(Routes.adminFixtures);

    /// One section: its title, then the card (or loading / error).
    List<Widget> section<T>(
      AsyncValue<T> async,
      String title,
      Widget Function(T value) build, {
      String? trailing,
      VoidCallback? onTap,
      double top = 20,
    }) => [
      DashboardSectionTitle(
        title: title,
        trailing: trailing,
        onTap: onTap,
        top: top,
      ),
      async.when(
        // A list that can't be read any more keeps what it had
        skipError: true,
        loading: () => const _LoadingCard(),
        error: (error, _) => _ErrorCard(error: error),
        data: build,
      ),
    ];

    List<Widget> needs({double top = 20}) {
      final left = waitingAsync.whenData((w) => w.without(matches.shownIds));
      return section(
        left,
        matchDay ? 'Also waiting' : 'Needs you',
        (w) => w.isEmpty ? const AllCaughtUpCard() : NeedsYouCard(waiting: w),
        trailing: switch (left.value) {
          final w? when !w.isEmpty =>
            matchDay ? '${w.total}, not urgent' : '${w.total} waiting',
          _ => null,
        },
        top: top,
      );
    }

    List<Widget> day(String title, {double top = 20}) => section(
      matchesAsync,
      title,
      (m) => DayPages(day: m.shown, sheetsUnread: m.sheetsUnread),
      trailing: 'Fixtures ›',
      onTap: fixtures,
      top: top,
    );
    List<Widget> coming({double top = 20}) => [
      if (matches.next.isNotEmpty) ...[
        DashboardSectionTitle(
          title: 'Coming up',
          trailing: 'Fixtures ›',
          onTap: fixtures,
          top: top,
        ),
        ComingUpRows(days: matches.next.take(3).toList()),
      ],
    ];
    List<Widget> next({double top = 20}) => section(
      matchesAsync,
      'Next matches',
      (m) => NextMatches(days: m.next, now: now),
      trailing: 'Fixtures ›',
      onTap: fixtures,
      top: top,
    );
    List<Widget> yesterday({double top = 20}) => [
      if (!matchDay && matches.yesterday.isNotEmpty)
        ...day('Yesterday', top: top),
    ];
    final glance = section(
      statsAsync,
      'League at a glance',
      (s) => GlanceTiles(
        stats: s,
        perRow: three
            ? 6
            : wide
            ? 3
            : 2,
      ),
    );
    void players() => context.go(Routes.fromHome(Routes.adminPlayers));
    final playersTile = section(
      statsAsync,
      'Players',
      (s) => PlayersCard(stats: s),
      trailing: 'Players ›',
      onTap: players,
    );
    final stats = section(
      ref.watch(seasonLeadersProvider),
      'Season stats',
      (l) => SeasonStatsCard(leaders: l),
    );

    Widget columns(List<List<Widget>> parts) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, part) in parts.indexed) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: part,
            ),
          ),
        ],
      ],
    );
    final charts = [
      if (three)
        columns([
          section(
            statsAsync,
            'Players by competition',
            (s) => CompetitionChart(stats: s),
            trailing: 'Players ›',
            onTap: players,
          ),
          section(
            statsAsync,
            'Players by position',
            (s) => PositionChart(stats: s),
          ),
          stats,
        ])
      else if (wide)
        columns([playersTile, stats]),
    ];

    final content = <Widget>[
      if (laptop) ...[
        if (matchDay)
          columns([
            day('Today', top: 2),
            [...coming(top: 2), ...needs(top: matches.next.isEmpty ? 2 : 20)],
          ])
        else ...[
          ...yesterday(top: 2),
          columns([
            needs(top: matches.yesterday.isEmpty ? 2 : 20),
            next(top: matches.yesterday.isEmpty ? 2 : 20),
          ]),
        ],
        ...glance,
        ...charts,
      ] else if (matchDay) ...[
        ...day('Today', top: 2),
        ...coming(),
        ...needs(),
        if (!wide) ...stats,
        ...glance,
        if (wide) ...charts else ...playersTile,
      ] else ...[
        ...yesterday(top: 2),
        ...needs(top: matches.yesterday.isEmpty ? 2 : 20),
        ...next(),
        ...glance,
        if (wide) ...charts else ...[...playersTile, ...stats],
      ],
      const LiveNote(),
    ];

    final date = formatLongDate(now).replaceFirst(RegExp(r' \d{4}$'), '');
    final phoneSearch = _searching && !laptop;
    final header = DashboardHeader(
      wide: wide,
      now: now,
      refreshLists: _refreshLists,
      season: false,
      small: matchDay,
      label: matchDay ? matchDayLabel(matches.today) : 'GEDFA CONNECT · FA',
      subtitle: matchDay
          ? '$date · ${matchCount(matches.today.length)} today'
          : '$date · Season ${Season.label(Season.current)}',
      tags: matchDay || phoneSearch ? const [] : null,
      below: matchDay && !phoneSearch ? DayNumbers(day: matches.today) : null,
      search: laptop
          ? Visibility.maintain(
              visible: !_searching,
              child: HeaderSearchBox(onTap: _openSearch),
            )
          : SearchToggleButton(
              open: _searching,
              onPressed: _searching ? _close : _openSearch,
            ),
    );
    final search = HomeSearch(
      now: now,
      open: _openFound,
      onClose: _close,
      onOutside: laptop ? _close : null,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White status bar icons over the blue header
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            PullToRefresh(
              lists: _refreshLists,
              child: ListView(
                controller: _scroll,
                padding: EdgeInsets.zero,
                children: [
                  header,
                  if (phoneSearch)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                      child: search,
                    )
                  else
                    Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Padding(
                          padding: wide
                              ? const EdgeInsets.fromLTRB(28, 22, 28, 30)
                              : const EdgeInsets.fromLTRB(14, 16, 14, 22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: content,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Where the box in the header is: left of ↻ and the bell
            if (_searching && laptop)
              Positioned(
                top: MediaQuery.paddingOf(context).top + 20,
                right: 20 + 48 + 6 + 48 + 6,
                width: HeaderSearchBox.width,
                child: search,
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      padding: const EdgeInsets.all(18),
      child: Text(appErrorMessage(error)),
    );
  }
}

/// Grey rows of the same shape while the numbers load.
class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    final grey = dashboardBorder(context);

    Widget block(double width, double height, double radius) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: grey,
        borderRadius: BorderRadius.circular(radius),
      ),
    );

    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  block(38, 38, 12),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        block(120, 12, 6),
                        const SizedBox(height: 6),
                        block(180, 10, 5),
                      ],
                    ),
                  ),
                  block(30, 26, 99),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
