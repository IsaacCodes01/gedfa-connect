import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/season_stats_provider.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/presentation/share_picture_sheet.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ground.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_overview.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ranking.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';

/// Season stats (HT7, mockup ht-home-screens.html, "Season stats"), opened
/// from the card on the FA's Home. The dropdown picks Overview or one
/// category with its full ranking; the pills pick the side (Division, U13…)
/// and the kind of match. Everything comes from approved reports.
class SeasonStatsScreen extends ConsumerStatefulWidget {
  const SeasonStatsScreen({super.key});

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
  var _shown = _page;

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
      _search.clear();
    });
  }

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
    final stats = ref.watch(seasonStatsProvider((_side, _comp)));
    final value = stats.value;

    final Widget body;
    if (stats.hasError) {
      body = ErrorView(
        message: appErrorMessage(stats.error!),
        onRetry: () => ref
          ..invalidate(seasonFixturesProvider)
          ..invalidate(approvedReportsProvider)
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: laptop ? 380 : double.infinity,
                    ),
                    child: StatsDropdown(
                      category: _category,
                      onChanged: _pickCategory,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                StatsPills(
                  side: _side,
                  comp: _comp,
                  onSide: (s) => _pick(() => _side = s),
                  onComp: (c) => _pick(() => _comp = c),
                ),
                if (_category == StatCategory.overview)
                  value.isEmpty
                      ? NoStatsYet(
                          icon: compIcon(_comp),
                          title: _comp == StatComp.all
                              ? 'No matches yet'
                              : 'No ${_comp.label} matches yet',
                          line: _noneLine,
                        )
                      : StatsOverview(stats: value, wide: laptop)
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
              title: 'Season stats',
              line: '${Season.label(Season.current)} · approved reports only',
              fallback: Routes.adminHome,
              action: IconButton(
                tooltip: 'Share a picture',
                // Nothing to show on a picture yet
                onPressed: value == null || value.isEmpty
                    ? null
                    : () => showStatsPictures(
                        context,
                        stats: value,
                        side: _side,
                        comp: _comp,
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

  Widget _ranking(SeasonStats stats, bool laptop) {
    final photos = {
      for (final p in ref.watch(allPlayersProvider).value ?? const <Player>[])
        p.id: p.thumbUrl ?? p.photoUrl,
    };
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
      // A goalkeeper who was replaced has no clean sheet; the team has
      none: _category == StatCategory.cleanSheets && !teams
          ? 'No goalkeeper has a clean sheet here this season.'
          : 'Nobody has ${_category.unit} here this season.',
    );

    final search = StatsSearch(
      controller: _search,
      hint: _teams && !laptop ? 'Find a team' : 'Find a player or team',
      onChanged: () => _pick(() {}),
    );
    final head = StatsTotal(
      category: _category,
      total: stats.total(_category),
      line:
          '${_category.unit} · ${_side.fullLabel}'
          '${_comp == StatComp.all ? '' : ' ${_comp.label}'}',
    );
    final players = _category == StatCategory.cleanSheets
        ? 'Goalkeepers'
        : 'Players';

    if (laptop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: head),
              SizedBox(width: 320, child: search),
            ],
          ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head,
        StatsSwitch(
          left: players,
          right: 'Teams',
          onRight: _teams,
          onChanged: (teams) => _pick(() => _teams = teams),
        ),
        const SizedBox(height: 10),
        search,
        const SizedBox(height: 8),
        list(teams: _teams),
      ],
    );
  }
}
