import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/season_stats_provider.dart';
import 'package:gedfa_connect/features/match_reports/data/stats_photos_provider.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/domain/stats_picture.dart';
import 'package:gedfa_connect/features/match_reports/presentation/share_picture_sheet.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/my_team_stats.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ground.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_overview.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ranking.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';

/// Season stats (HT7; the layout of Season Stats 2, mockup
/// ss-season-stats-2.html), opened from the card on the FA's Home. The big
/// dropdown picks Overview or one category with its full ranking; the two
/// slim ones pick the side (Division, U13…) and the kind of match; the 🔍
/// finds a player or team. Everything comes from approved reports.
///
/// Teams and referees have the same page, only to look at (Season Stats 2,
/// D). A team also has My team: its own numbers and its own pictures.
class SeasonStatsScreen extends ConsumerStatefulWidget {
  const SeasonStatsScreen({
    super.key,
    this.viewer = UserRole.faAdmin,
    this.mine = false,
  });

  /// Whose area it is in: ← goes to that Home, only the FA shares the
  /// league's pictures, and a team has My team.
  final UserRole viewer;

  /// A team: open on My team.
  final bool mine;

  @override
  ConsumerState<SeasonStatsScreen> createState() => _SeasonStatsScreenState();
}

class _SeasonStatsScreenState extends ConsumerState<SeasonStatsScreen> {
  /// How many names come at a time.
  static const _page = 12;

  final _scroll = ScrollController();
  final _search = TextEditingController();
  var _category = StatCategory.overview;
  var _side = StatSide.division;
  var _comp = StatComp.all;
  var _teams = false;

  /// A team: My team, not the league.
  late var _mine = widget.mine;
  var _sort = StatCategory.goals;
  var _shown = _page;

  /// The 🔍 was tapped: the field is open.
  var _searching = false;

  /// The longest list on the page now: nothing to load past it.
  var _longest = 0;

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  /// A new choice starts at the first names again.
  void _pick(VoidCallback change) => setState(() {
    change();
    _shown = _page;
  });

  void _pickCategory(StatCategory c) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _pick(() {
      _category = c;
      _searching = false;
      _search.clear();
    });
  }

  void _closeSearch() => _pick(() {
    _searching = false;
    _search.clear();
  });

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_more);
  }

  /// Near the end of the page: the next names. Asked while scrolling, and
  /// after every drawing, so a tall screen is filled without scrolling.
  void _more() {
    if (!mounted || !_scroll.hasClients) return;
    if (_shown < _longest && _scroll.position.extentAfter < 300) {
      setState(() => _shown += _page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final laptop = screenSizeOf(context) == ScreenSize.expanded;
    final team = widget.viewer == UserRole.teamAdmin
        ? ref.watch(myTeamProvider).value
        : null;
    final mine = _mine && team != null;
    if (mine) {
      // Only the club's own sides
      final own = _sidesOf(team);
      if (own.isNotEmpty && !own.contains(_side)) _side = own.first;
    }
    final stats = ref.watch(seasonStatsProvider((_side, _comp)));
    final value = stats.value;

    final Widget body;
    if (stats.hasError) {
      body = ErrorView(
        message: appErrorMessage(stats.error!),
        onRetry: () => ref
          ..invalidate(seasonFixturesProvider)
          ..invalidate(matchStatsProvider)
          ..invalidate(seasonCupsProvider),
      );
    } else if (value == null) {
      body = const LoadingView(message: 'Counting the season…');
    } else {
      _longest = 0;
      body = StatsGround(
        child: SingleChildScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: laptop
              ? const EdgeInsets.fromLTRB(28, 20, 28, 40)
              : const EdgeInsets.fromLTRB(16, 14, 16, 26),
          child: ResponsiveCenter(
            maxWidth: 1180,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _filters(laptop, mine ? _sidesOf(team) : null),
                SizedBox(height: laptop ? 16 : 14),
                if (mine)
                  _myTeam(value, team.id, laptop)
                else if (_category == StatCategory.overview)
                  value.isEmpty
                      ? NoStatsYet(
                          icon: compIcon(_comp),
                          title: _comp == StatComp.all
                              ? 'No matches yet'
                              : 'No ${_comp.label} matches yet',
                          line: _noneLine,
                        )
                      : _search.text.trim().isEmpty
                      ? StatsOverview(
                          stats: value,
                          photos: ref.watch(statsPhotosProvider),
                          wide: laptop,
                        )
                      : _people(value)
                else
                  _ranking(value, laptop),
              ],
            ),
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StatsHeader(
              title: mine ? 'My team' : 'Season stats',
              line: widget.viewer == UserRole.teamAdmin
                  ? 'Approved reports only'
                  : '${Season.label(Season.current)} · approved reports only',
              fallback: switch (widget.viewer) {
                UserRole.faAdmin => Routes.adminHome,
                UserRole.teamAdmin => Routes.teamHome,
                UserRole.referee => Routes.referee,
              },
              action: widget.viewer != UserRole.faAdmin
                  ? (team == null ? null : _otherView(team))
                  : IconButton(
                      tooltip: 'Share a picture',
                      // Nothing to show on a picture yet
                      onPressed:
                          value == null ||
                              StatsPicture.kindsFor(
                                value,
                                category: _category,
                                comp: _comp,
                              ).isEmpty
                          ? null
                          : () => showStatsPictures(
                              context,
                              stats: value,
                              side: _side,
                              comp: _comp,
                              category: _category,
                              teams: _teams,
                              players:
                                  ref.read(allPlayersProvider).value ??
                                  const [],
                            ),
                      icon: const Icon(Icons.share_rounded),
                    ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  String get _noneLine =>
      'The numbers come when GEDFA approves the first report of a '
      '${_side.fullLabel}${_comp == StatComp.all ? '' : ' ${_comp.label}'} '
      'match.';

  static List<StatSide> _sidesOf(Team team) => [
    if (team.categories.contains(Competition.division)) StatSide.division,
    for (final s in StatSide.values)
      if (team.ageGroups.contains(s.group)) s,
  ];

  /// "My team" with the crest, or back to "League".
  Widget _otherView(Team team) => Semantics(
    button: true,
    child: Material(
      color: Colors.white.withValues(alpha: 0.16),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('myTeamOrLeague'),
        onTap: () {
          if (_scroll.hasClients) _scroll.jumpTo(0);
          _pick(() {
            _mine = !_mine;
            _searching = false;
            _search.clear();
          });
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.only(left: 6, right: 13),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_mine)
                const CircleAvatar(
                  radius: 15,
                  backgroundColor: Colors.white24,
                  child: Icon(
                    Icons.leaderboard_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                )
              else
                MediaQuery.withNoTextScaling(
                  child: TeamLogo(
                    label: team.shortName,
                    color: team.logoColor,
                    url: team.logoUrl,
                    size: 30,
                  ),
                ),
              const SizedBox(width: 8),
              Text(
                _mine ? 'League' : 'My team',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _myTeam(SeasonStats stats, String teamId, bool laptop) {
    final team = stats.teamSeason(teamId);
    if (team == null) {
      return NoStatsYet(
        icon: compIcon(_comp),
        title: _comp == StatComp.all
            ? 'No matches yet'
            : 'No ${_comp.label} matches yet',
        line: 'The numbers come when GEDFA approves the first report.',
      );
    }
    return MyTeamStats(
      team: team,
      photos: ref.watch(statsPhotosProvider),
      by: _sort,
      onSort: (c) => setState(() => _sort = c),
      onShare: () => showTeamPictures(
        context,
        stats: stats,
        team: team,
        side: _side,
        comp: _comp,
        by: _sort,
        players: ref.read(teamPlayersProvider).value ?? const [],
      ),
      wide: laptop,
    );
  }

  /// Phone: the big dropdown and 🔍 (or the open search), then the two slim
  /// dropdowns. Laptop: all on one line. My team ([own]) has only the two
  /// slim ones, with the club's own sides.
  Widget _filters(bool laptop, List<StatSide>? own) {
    const gap = SizedBox(width: 10);
    final category = StatsDropdown<StatCategory>(
      key: const ValueKey('statDropdown'),
      name: 'Showing',
      value: _category,
      values: StatCategory.values,
      label: (c) => c.label,
      keyOf: (c) => 'stat-${c.name}',
      iconOf: (c) => c,
      height: StatsSearchButton.size,
      // On a phone the list is as wide as the page
      menuExtra: laptop ? 0 : 10 + StatsSearchButton.size,
      onChanged: _pickCategory,
    );
    final height = laptop ? StatsSearchButton.size : 42.0;
    final sideAndComp = [
      Expanded(
        child: StatsDropdown<StatSide>(
          key: const ValueKey('sideDropdown'),
          name: 'Category',
          height: height,
          value: _side,
          values: own ?? StatSide.values,
          label: (s) => s.label,
          shown: _side.fullLabel,
          keyOf: (s) => 'side-${s.name}',
          onChanged: (s) => _pick(() => _side = s),
        ),
      ),
      gap,
      Expanded(
        child: StatsDropdown<StatComp>(
          key: const ValueKey('compDropdown'),
          name: 'Competition',
          height: height,
          value: _comp,
          values: StatComp.values,
          label: (c) => c.label,
          shown: _comp.fullLabel,
          keyOf: (c) => 'comp-${c.name}',
          onChanged: (c) => _pick(() => _comp = c),
        ),
      ),
    ];
    if (own != null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Row(children: sideAndComp),
        ),
      );
    }
    final button = StatsSearchButton(
      onTap: () => setState(() => _searching = true),
    );
    final field = StatsSearchField(
      controller: _search,
      hint: _category == StatCategory.overview
          ? 'Find a player or team'
          : 'Find in ${_category.label}',
      onChanged: () => _pick(() {}),
      onClose: _closeSearch,
    );
    if (laptop) {
      return Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: _searching ? 1060 : 860),
          child: Row(
            children: [
              Expanded(child: category),
              gap,
              ...sideAndComp,
              gap,
              if (_searching) Expanded(child: field) else button,
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_searching)
          field
        else
          Row(
            children: [
              Expanded(child: category),
              gap,
              button,
            ],
          ),
        const SizedBox(height: 12),
        Row(children: sideAndComp),
      ],
    );
  }

  Widget _people(SeasonStats stats) {
    final found = searchSums(stats.everybody, _search.text);
    _longest = found.length;
    WidgetsBinding.instance.addPostFrameCallback((_) => _more());
    return StatsPeople(
      found: found,
      query: _search.text,
      shown: _shown,
      photos: ref.watch(statsPhotosProvider),
    );
  }

  Widget _ranking(SeasonStats stats, bool laptop) {
    final photos = ref.watch(statsPhotosProvider);
    final mine = widget.viewer == UserRole.teamAdmin
        ? ref.watch(myTeamProvider).value?.id
        : null;
    final everyone = {
      for (final teams in [false, true])
        teams: stats.ranking(_category, teams: teams),
    };
    final query = _search.text;
    _longest = [
      for (final teams in laptop ? const [false, true] : [_teams])
        searchRows(everyone[teams]!, query).length,
    ].reduce((a, b) => a > b ? a : b);
    WidgetsBinding.instance.addPostFrameCallback((_) => _more());

    Widget list({required bool teams}) => StatsRanking(
      category: _category,
      all: everyone[teams]!,
      query: query,
      shown: _shown,
      photos: photos,
      mine: mine,
      // A goalkeeper who was replaced has no clean sheet; the team has
      none: _category == StatCategory.cleanSheets && !teams
          ? 'No goalkeeper has a clean sheet here this season.'
          : 'No ${_category.unit} here this season.',
    );

    final head = StatsTotal(category: _category, total: stats.total(_category));
    final players = _category == StatCategory.cleanSheets
        ? 'Goalkeepers'
        : 'Players';

    if (laptop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final teams in const [false, true]) ...[
                if (teams) const SizedBox(width: 44),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 14, bottom: 8),
                        child: Text(
                          teams ? 'Teams' : players,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      list(teams: teams),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      );
    }
    final who = StatsSwitch(
      left: players,
      right: 'Teams',
      onRight: _teams,
      onChanged: (teams) => _pick(() => _teams = teams),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            // Large text on a narrow phone: the switch goes under the total
            final room =
                box.maxWidth / MediaQuery.textScalerOf(context).scale(1);
            return room < 270
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [head, const SizedBox(height: 8), who],
                  )
                : Row(
                    children: [
                      Expanded(child: head),
                      const SizedBox(width: 9),
                      SizedBox(
                        width: math.min(194, box.maxWidth * 0.56),
                        child: who,
                      ),
                    ],
                  );
          },
        ),
        const SizedBox(height: 8),
        list(teams: _teams),
      ],
    );
  }
}
