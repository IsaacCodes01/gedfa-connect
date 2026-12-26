import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/notification_bell.dart';
import 'package:gedfa_connect/core/widgets/spotlight.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/dashboard/domain/dashboard_stats.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/player_suggestion.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/player_photo.dart';
import 'package:gedfa_connect/features/screening/presentation/widgets/next_screening_strip.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/suspensions/data/player_suspension_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_suggestion.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the FA Players.
final _refreshLists = <ProviderOrFamily>[allPlayersProvider, allTeamsProvider];

/// FA, Players tab: every team with how many players it has, how many are
/// approved and how many are waiting. Teams with players to review come
/// first. Tap a team to see its players by position.
///
/// The search (the magnifier in the app bar) also finds single players by
/// name, player ID or #number, across all teams.
///
/// 2.14b (board J5): a "Division | Juvenile" switch. Juvenile shows how
/// many children wait for screening in each age group, and the teams with
/// their age groups. The switch lives in the address (`?view=juvenile`),
/// so the bell and the Back button can open either.
///
/// MT-c (mockup MT3): the summary card (navy for Division, violet for
/// Juvenile) with glass boxes, the pill switch, the next screening as a
/// small card with a calendar block, team cards with a gold edge when
/// something waits, and the app-bar search of FA Teams.
class FaPlayerTeamsScreen extends ConsumerStatefulWidget {
  const FaPlayerTeamsScreen({
    super.key,
    this.juvenile = false,
    this.fromHome = false,
    this.notReady = false,
    this.tap,
  });

  /// From the Squads ready tile on Home (HT6): only the Division teams
  /// without a full matchday squad. [tap] is new for every tap.
  final bool notReady;
  final String? tap;

  /// True: the Juvenile side is showing.
  final bool juvenile;

  /// Opened from a "Needs you" row on Home: back arrow to Home (2.12a)
  final bool fromHome;

  @override
  ConsumerState<FaPlayerTeamsScreen> createState() =>
      _FaPlayerTeamsScreenState();
}

class _FaPlayerTeamsScreenState extends ConsumerState<FaPlayerTeamsScreen> {
  bool _searching = false;
  late bool _notReady = widget.notReady;

  @override
  void didUpdateWidget(FaPlayerTeamsScreen old) {
    super.didUpdateWidget(old);
    // The tab keeps this screen alive; a new tap on the tile still counts
    if (widget.tap != old.tap) _notReady = widget.notReady;
  }

  /// MT-k: what the search finds, for the card under the box. Filled while
  /// the page builds its lists (a new list each build).
  var _found = <SearchSuggestion>[];
  String _search = '';

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _search = '';
  });

  @override
  Widget build(BuildContext context) {
    _found = [];
    final teamsAsync = ref.watch(allTeamsProvider);
    final playersAsync = ref.watch(allPlayersProvider);

    Widget body;
    final error = teamsAsync.error ?? playersAsync.error;
    if (error != null) {
      body = ErrorView(
        message: appErrorMessage(error),
        onRetry: () {
          ref.invalidate(allTeamsProvider);
          ref.invalidate(allPlayersProvider);
        },
      );
    } else if (!teamsAsync.hasValue || !playersAsync.hasValue) {
      body = const LoadingView(message: 'Loading the teams…');
    } else {
      final teams = teamsAsync.requireValue;
      final all = playersAsync.requireValue;
      final division = [
        for (final p in all)
          if (!p.isJuvenile) p,
      ];
      final juvenile = [
        for (final p in all)
          if (p.isJuvenile) p,
      ];
      final viewSwitch = PillSwitch<bool>(
        options: [
          PillSwitchOption(
            false,
            'Division',
            icon: AppIcons.teamCrest,
            count: division
                .where((p) => p.status == ApprovalStatus.pending)
                .length,
          ),
          PillSwitchOption(
            true,
            'Juvenile',
            icon: Icons.child_care_rounded,
            count: juvenile.where((p) => p.isWaitingForScreening).length,
            color: AppColors.violetInk,
          ),
        ],
        selected: widget.juvenile,
        onChanged: (value) {
          if (value == widget.juvenile) return;
          // A new search for each side
          setState(() => _search = '');
          // The back arrow to Home stays when switching sides
          context.goKeepingHome(
            value ? Routes.adminPlayersJuvenile : Routes.adminPlayers,
          );
        },
      );
      body = widget.juvenile
          ? _juvenileBody(viewSwitch, teams, juvenile)
          : _body(viewSwitch, teams, division);
    }

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Players',
        subtitle: 'Gomoa East District FA',
        leading: widget.fromHome ? const BackToHomeButton() : null,
        actions: [
          SearchToggleButton(open: _searching, onPressed: _toggleSearch),
          RefreshButton(lists: _refreshLists),
          const NotificationBell(),
        ],
      ),
      body: PullToRefresh(
        lists: _refreshLists,
        child: FloatingSearchLayout(
          // A new box (and new words) for each side
          key: ValueKey(widget.juvenile),
          open: _searching,
          hint: widget.juvenile
              ? 'Search a team, child or ID'
              : 'Team, player name, ID or #number',
          onChanged: (value) => setState(() => _search = value),
          onClose: _toggleSearch,
          suggestions: _found,
          noMatchHint: widget.juvenile
              ? 'Search by team, child or player ID.'
              : 'Search by team, player name, ID or #number.',
          child: body,
        ),
      ),
    );
  }

  /// Suspended players in force, in Division or in Juvenile.
  int _bansIn(Competition category) => ref
      .watch(faBansProvider)
      .values
      .where((b) => b.suspension.competition.category == category)
      .length;

  Widget _page(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
    children: [
      ResponsiveCenter(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );

  /// The Juvenile side (board J5): waiting per age group, then the teams
  /// with an age-group pill each. The search finds teams and children.
  Widget _juvenileBody(
    Widget viewSwitch,
    List<Team> teams,
    List<Player> players,
  ) {
    // Per team, per age group: how many children, how many waiting
    final stats = <String, Map<AgeGroup, _GroupCount>>{};
    for (final player in players) {
      final group = player.ageGroup;
      if (group == null) continue;
      final count = stats
          .putIfAbsent(player.teamId, () => {})
          .putIfAbsent(group, _GroupCount.new);
      count.total++;
      if (player.isWaitingForScreening) count.waiting++;
    }
    int waitingIn(AgeGroup group) => players
        .where((p) => p.ageGroup == group && p.isWaitingForScreening)
        .length;
    int waitingAt(String teamId) => (stats[teamId]?.values ?? const []).fold(
      0,
      (sum, c) => sum + c.waiting,
    );
    final waitingAll = players.where((p) => p.isWaitingForScreening).length;

    // Juvenile teams (and any team that still has juvenile players)
    final shownTeams =
        teams
            .where(
              (team) =>
                  team.categories.contains(Competition.juvenile) ||
                  stats.containsKey(team.id),
            )
            .where(
              (team) => matchesSearch(_search, [
                team.name,
                team.shortName,
                team.sideName(Competition.juvenile),
              ]),
            )
            .toList()
          ..sort((a, b) {
            final byWaiting = waitingAt(b.id).compareTo(waitingAt(a.id));
            return byWaiting != 0
                ? byWaiting
                : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    final searching = _search.trim().isNotEmpty;
    final matchingChildren = !searching
        ? const <Player>[]
        : players.where((p) => p.matches(_search)).take(20).toList();
    if (searching) {
      _found.addAll([
        for (final child in matchingChildren)
          playerSuggestion(
            child,
            team: child.teamName,
            group: 'Children',
            onTap: () =>
                context.pushKeepingHome(Routes.adminJuvenileChild(child.id)),
          ),
        for (final team in shownTeams)
          teamSuggestion(
            name: team.sideName(Competition.juvenile),
            color: team.logoColor,
            url: team.logoUrl,
            subtitle: team.town,
            group: 'Teams',
            onTap: () => context.open(Routes.adminTeamJuvenile(team.id)),
          ),
      ]);
    }

    return _page([
      viewSwitch,
      const SizedBox(height: 12),
      SummaryCard(
        label: 'Juvenile · waiting for screening',
        big: '$waitingAll ${waitingAll == 1 ? 'child' : 'children'}',
        small: 'waiting',
        watermark: Icons.child_care_rounded,
        colors: AppColors.violetGradient,
        glass: [
          for (final group in AgeGroup.values)
            GlassFact(
              number: '${waitingIn(group)}',
              word: group.label,
              gold: waitingIn(group) > 0,
            ),
          GlassFact(
            number: '${_bansIn(Competition.juvenile)}',
            word: 'suspended',
            arrow: true,
            onTap: () => context.open(Routes.adminSuspended),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const NextScreeningStrip(),
      const SizedBox(height: 14),
      if (matchingChildren.isNotEmpty) ...[
        LineTitle('Children · ${matchingChildren.length}'),
        for (final child in matchingChildren) ...[
          _PlayerResult(
            player: child,
            query: _search,
            onTap: () =>
                context.pushKeepingHome(Routes.adminJuvenileChild(child.id)),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 6),
      ],
      // Nothing found: the floating card under the search box says so
      if (shownTeams.isEmpty && matchingChildren.isEmpty)
        searching
            ? const SizedBox.shrink()
            : const EmptyArt(
                title: 'No juvenile teams yet',
                message:
                    'Approved clubs in the Juvenile competition will appear '
                    'here.',
                icon: Icons.child_care_rounded,
                tick: false,
              )
      else ...[
        LineTitle(
          searching
              ? 'Teams · ${shownTeams.length}'
              : 'Juvenile teams · waiting first',
        ),
        for (final team in shownTeams) ...[
          _JuvenileTeamCard(
            team: team,
            groups: stats[team.id] ?? const {},
            query: _search,
            onTap: () => context.open(Routes.adminTeamJuvenile(team.id)),
          ),
          const SizedBox(height: 10),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text(
            'Tap a team to see its children by age group, with photo, date '
            'of birth and parent. Decisions are made on the screening day.',
            style: TextStyle(
              fontSize: 11.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ]);
  }

  Widget _body(Widget viewSwitch, List<Team> teams, List<Player> players) {
    // Count each team's players by status (one pass over all players)
    final stats = <String, _TeamStats>{};
    for (final player in players) {
      stats.putIfAbsent(player.teamId, _TeamStats.new).add(player.status);
    }

    final pendingTotal = players
        .where((p) => p.status == ApprovalStatus.pending)
        .length;
    final approvedTotal = players
        .where((p) => p.status == ApprovalStatus.approved)
        .length;

    final squadSize =
        (ref.watch(leagueSettingsProvider).value ?? const LeagueSettings())
            .matchdaySquad;
    final searching = _search.trim().isNotEmpty;
    final onlyNotReady = _notReady && !searching;
    // Filter teams by the search, then: most to review first, then A to Z
    final shownTeams =
        (onlyNotReady
                ? DashboardStats.squadsNotReady(teams, players, squadSize)
                : teams)
            .where(
              (team) => matchesSearch(_search, [team.name, team.shortName]),
            )
            .toList()
          ..sort((a, b) {
            final byPending = (stats[b.id]?.pending ?? 0).compareTo(
              stats[a.id]?.pending ?? 0,
            );
            return byPending != 0
                ? byPending
                : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });

    // Players matching the search (name, player ID or #10), max 20
    final matchingPlayers = !searching
        ? const <Player>[]
        : players.where((p) => p.matches(_search)).take(20).toList();
    if (searching) {
      _found.addAll([
        for (final player in matchingPlayers)
          playerSuggestion(
            player,
            team: player.teamName,
            group: 'Players',
            onTap: () => context.pushKeepingHome(Routes.adminPlayer(player.id)),
          ),
        for (final team in shownTeams)
          teamSuggestion(
            name: team.name,
            color: team.logoColor,
            url: team.logoUrl,
            subtitle: [team.shortName, team.town].join(' · '),
            group: 'Teams',
            onTap: () => context.open(Routes.adminTeamPlayers(team.id)),
          ),
      ]);
    }

    return _page([
      viewSwitch,
      const SizedBox(height: 12),
      SummaryCard(
        label: 'Division · ${Season.label(Season.current)}',
        big: '$pendingTotal ${pendingTotal == 1 ? 'player' : 'players'}',
        small: 'to review',
        watermark: AppIcons.players,
        glass: [
          GlassFact(number: '$approvedTotal', word: 'approved'),
          GlassFact(number: '${teams.length}', word: 'teams'),
          GlassFact(
            number: '${_bansIn(Competition.division)}',
            word: 'suspended',
            arrow: true,
            onTap: () => context.open(Routes.adminSuspended),
          ),
        ],
      ),
      const SizedBox(height: 14),
      // Single players found by the search
      if (matchingPlayers.isNotEmpty) ...[
        LineTitle('Players · ${matchingPlayers.length}'),
        for (final player in matchingPlayers) ...[
          _PlayerResult(
            player: player,
            query: _search,
            onTap: () => context.pushKeepingHome(Routes.adminPlayer(player.id)),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 6),
      ],
      // Nothing found: the floating card under the search box says so
      if (onlyNotReady)
        Spotlight(
          key: ValueKey(widget.tap),
          on: true,
          child: _NotReadyLine(
            count: shownTeams.length,
            squadSize: squadSize,
            onAll: () => setState(() => _notReady = false),
          ),
        ),
      if (shownTeams.isEmpty && matchingPlayers.isEmpty)
        searching || onlyNotReady
            ? const SizedBox.shrink()
            : const EmptyArt(
                title: 'No teams yet',
                message: 'Approved teams and their players will appear here.',
                tick: false,
              )
      else ...[
        if (!onlyNotReady)
          LineTitle(
            searching
                ? 'Teams · ${shownTeams.length}'
                : 'Teams · to review first',
          ),
        for (final team in shownTeams) ...[
          _TeamCard(
            team: team,
            stats: stats[team.id] ?? _TeamStats(),
            query: _search,
            onTap: () => context.open(Routes.adminTeamPlayers(team.id)),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ]);
  }
}

/// "2 squads are not ready", what that means, and back to every team (HT6).
class _NotReadyLine extends StatelessWidget {
  const _NotReadyLine({
    required this.count,
    required this.squadSize,
    required this.onAll,
  });

  final int count;
  final int squadSize;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 2, 0, 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count == 0
                    ? 'Every squad is ready'
                    : count == 1
                    ? '1 squad is not ready'
                    : '$count squads are not ready',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                count == 0
                    ? '$squadSize or more approved Division players'
                    : 'Fewer than $squadSize approved Division players',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        TextButton(onPressed: onAll, child: const Text('Show all teams')),
      ],
    ),
  );
}

/// One team's children in one age group.
class _GroupCount {
  int total = 0;
  int waiting = 0;
}

/// A juvenile team (MT3): a rounded-square logo (a gold ring for a club's
/// "B" side), its juvenile name, "29 children", one pill per age group
/// (gold "U13 · 4 waiting", violet "U15 · 12") and on the right gold
/// "6 waiting" or green "Screened". Gold edge when children wait.
class _JuvenileTeamCard extends StatelessWidget {
  const _JuvenileTeamCard({
    required this.team,
    required this.groups,
    required this.query,
    required this.onTap,
  });

  final Team team;
  final Map<AgeGroup, _GroupCount> groups;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = groups.values.fold(0, (sum, c) => sum + c.total);
    final waiting = groups.values.fold(0, (sum, c) => sum + c.waiting);
    // A club in both competitions plays its juvenile matches as "… B"
    final isBSide =
        team.categories.contains(Competition.division) &&
        team.categories.contains(Competition.juvenile);

    final pills = [
      for (final group in AgeGroup.values)
        if (groups[group] case final count?)
          count.waiting > 0
              ? TonePill(
                  '${group.label} · ${count.waiting} waiting',
                  PillTone.gold,
                )
              : TonePill('${group.label} · ${count.total}', PillTone.violet),
    ];

    Widget logo(double size) => TeamLogo(
      label: team.sideShortName(Competition.juvenile),
      color: team.logoColor,
      url: team.logoUrl,
      size: size,
      square: true,
    );

    return EdgeCard(
      edge: waiting > 0 ? CardEdge.waiting : null,
      onTap: onTap,
      child: Row(
        children: [
          if (isBSide)
            Container(
              key: const ValueKey('bSideRing'),
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.ghanaGold, width: 2),
              ),
              child: logo(38),
            )
          else
            logo(46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HighlightText(
                  team.sideName(Competition.juvenile),
                  query: query,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  total == 0
                      ? 'No juvenile players yet'
                      : '$total ${total == 1 ? 'child' : 'children'}',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (pills.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Wrap(spacing: 4, runSpacing: 4, children: pills),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (waiting > 0)
                  TonePill('$waiting waiting', PillTone.gold)
                else if (total > 0)
                  const TonePill('Screened', PillTone.green),
                const SizedBox(height: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// How many players a team has in each status.
class _TeamStats {
  int approved = 0;
  int pending = 0;
  int rejected = 0;

  int get total => approved + pending + rejected;

  void add(ApprovalStatus status) {
    switch (status) {
      case ApprovalStatus.approved:
        approved++;
      case ApprovalStatus.pending:
        pending++;
      case ApprovalStatus.rejected:
        rejected++;
    }
  }
}

/// A team (MT3): a rounded-square logo, its name, "19 players · 14
/// approved", the coloured bar (green approved, gold pending, red
/// rejected) and on the right gold "4 to review" or green "Up to date".
/// Gold edge when players wait for review.
class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.team,
    required this.stats,
    required this.query,
    required this.onTap,
  });

  final Team team;
  final _TeamStats stats;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = stats.total == 0
        ? 'No players yet'
        : '${stats.total} ${stats.total == 1 ? 'player' : 'players'} · '
              '${stats.approved} approved';

    return EdgeCard(
      edge: stats.pending > 0 ? CardEdge.waiting : null,
      onTap: onTap,
      child: Row(
        children: [
          TeamLogo(
            label: initialsFor(team.name),
            color: team.logoColor,
            url: team.logoUrl,
            size: 46,
            square: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HighlightText(
                  team.name,
                  query: query,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  summary,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (stats.total > 0) ...[
                  const SizedBox(height: 6),
                  _ProgressBar(stats: stats),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (stats.pending > 0)
                  TonePill('${stats.pending} to review', PillTone.gold)
                else if (stats.total > 0)
                  const TonePill('Up to date', PillTone.green),
                const SizedBox(height: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Thin bar split into approved (green), pending (gold), rejected (red).
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.stats});

  final _TeamStats stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget part(int count, Color color) => count == 0
        ? const SizedBox.shrink()
        : Expanded(
            flex: count,
            child: ColoredBox(color: color),
          );

    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 6,
          color: isDark ? AppColors.darkBorder : AppColors.trackSoft,
          child: Row(
            // Make each coloured part fill the bar's 6 px height.
            // Without this, an empty ColoredBox is 0 px tall and invisible.
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              part(
                stats.approved,
                isDark ? AppColors.darkGreen : AppColors.ghanaGreen,
              ),
              part(stats.pending, AppColors.ghanaGold),
              part(stats.rejected, scheme.error),
            ],
          ),
        ),
      ),
    );
  }
}

/// A player found by the search (MT3): photo, name (the matching letters
/// marked), "Team · ID · #10" (a child: "Team · ID · U13"), ›.
class _PlayerResult extends StatelessWidget {
  const _PlayerResult({
    required this.player,
    required this.query,
    required this.onTap,
  });

  final Player player;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return EdgeCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          PlayerAvatar(name: player.fullName, url: player.thumbUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HighlightText(
                  player.fullName,
                  query: query,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                HighlightText(
                  [
                    player.teamName,
                    ?player.playerCode,
                    player.ageGroup?.label ?? '#${player.jerseyNo}',
                  ].join(' · '),
                  query: query,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
