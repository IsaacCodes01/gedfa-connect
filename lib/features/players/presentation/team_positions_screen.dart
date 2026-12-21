import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/notification_bell.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/players/data/player_profile_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/player_suggestion.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/position_rows.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Team admin, Profiles tab: Player profiles, the team manager's view
/// (2.3d; new look MT-k, mockup MT7).
///
/// - 🔍 in the app bar: name, player ID or #number; the players that match
///   float under the box (tap one to open the profile) and filter the page.
/// - The green-into-navy card: "8 can play of 12" (approved and available:
///   who can go on a team sheet), the captain and vice-captain, and boxes
///   available · injured · unavailable that filter the list (tap again for
///   everyone).
/// - All · GK · DEF · MID · FWD pills; one group → rows by detailed position.
/// - Cards: the availability strip, "RCB · 24 yrs", "1.82 m · Right", C / VC.
///
/// Division only for now (Juvenile waits for GEDFA's age rules).
class TeamPositionsScreen extends ConsumerStatefulWidget {
  const TeamPositionsScreen({super.key});

  @override
  ConsumerState<TeamPositionsScreen> createState() =>
      _TeamPositionsScreenState();
}

class _TeamPositionsScreenState extends ConsumerState<TeamPositionsScreen> {
  PositionGroup? _group; // null = All
  Availability? _filter; // null = everyone
  bool _searching = false;
  String _search = '';

  /// What the search finds, for the card under the box (a new list each
  /// build, filled while the page builds).
  var _found = <SearchSuggestion>[];

  static const _category = 'division';

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _search = '';
  });

  @override
  Widget build(BuildContext context) {
    _found = [];
    final team = ref.watch(myTeamProvider).value;
    final playersAsync = ref.watch(teamPlayersProvider);
    final profilesAsync = ref.watch(teamProfilesProvider);
    final armbands =
        ref.watch(armbandsProvider(_category)).value ?? const Armbands();

    Widget body;
    var hasPlayers = false;
    final error = playersAsync.error ?? profilesAsync.error;
    if (error != null) {
      body = ErrorView(
        message: appErrorMessage(error),
        onRetry: () {
          ref.invalidate(teamPlayersProvider);
          ref.invalidate(teamProfilesProvider);
        },
      );
    } else if (!playersAsync.hasValue || !profilesAsync.hasValue) {
      body = const LoadingView(message: 'Getting your squad…');
    } else {
      final division = playersAsync.requireValue
          .where((p) => p.category == Competition.division)
          .toList();
      hasPlayers = division.isNotEmpty;
      body = _body(
        team?.name ?? 'Your team',
        division,
        profilesAsync.requireValue,
        armbands,
      );
    }

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Player profiles',
        subtitle: team == null ? null : '${team.name} · Division',
        actions: [
          if (hasPlayers)
            SearchToggleButton(open: _searching, onPressed: _toggleSearch),
          const NotificationBell(),
        ],
      ),
      body: FloatingSearchLayout(
        open: _searching,
        hint: 'Name, player ID or #number',
        onChanged: (value) => setState(() => _search = value),
        onClose: _toggleSearch,
        suggestions: _found,
        child: body,
      ),
    );
  }

  Widget _body(
    String teamName,
    List<Player> division,
    Map<String, PlayerProfile> profiles,
    Armbands armbands,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (division.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 40, 16, 32),
        children: const [
          EmptyArt(
            title: 'No players yet',
            message:
                'Add players on the Squad tab. They appear here by position.',
            icon: Symbols.groups_3_rounded,
            tick: false,
          ),
        ],
      );
    }

    PlayerProfile profileOf(Player p) =>
        profiles[p.id] ?? PlayerProfile.empty(p.id, p.teamId);

    // Availability counts: approved players only (others can't play anyway)
    final approved = division
        .where((p) => p.status == ApprovalStatus.approved)
        .toList();
    int countAvail(Availability a) =>
        approved.where((p) => profileOf(p).availability == a).length;
    final canPlay = countAvail(Availability.available);

    // A box chosen: only approved players with that availability; then
    // the search words
    final filter = _filter;
    final searching = _search.trim().isNotEmpty;
    final pool =
        (filter == null
                ? division
                : approved.where((p) => profileOf(p).availability == filter))
            .where((p) => p.matches(_search))
            .toList();
    final group = _group;
    final inGroup = [
      for (final p in pool)
        if (group == null || p.positionGroup == group) p,
    ];
    if (searching) {
      _found.addAll([
        for (final p in [
          ...inGroup,
        ]..sort((a, b) => a.fullName.compareTo(b.fullName)))
          playerSuggestion(
            p,
            onTap: () => context.push(Routes.teamPlayerProfile(p.id)),
          ),
      ]);
    }

    final sections = group == null
        ? sectionsByGroup(pool, isDark: isDark)
        : sectionsByPosition(inGroup, group, isDark: isDark);

    int countIn(PositionGroup? g) => g == null
        ? pool.length
        : pool.where((p) => p.positionGroup == g).length;

    // "avg age 22 · 1.79 m" (height only from players who filled it in)
    String headingTrailing(PlayerSection section) {
      final heights = [for (final p in section.players) ?profileOf(p).heightCm];
      if (heights.isEmpty) return 'avg age ${section.averageAge}';
      final avg = heights.reduce((a, b) => a + b) / heights.length / 100;
      return 'avg age ${section.averageAge} · ${avg.toStringAsFixed(2)} m';
    }

    final extras = {
      for (final p in division)
        p.id: CardExtra(
          badge: armbands.badgeFor(p.id),
          availability: profileOf(p).availability,
          line: [
            profileOf(p).heightText ?? 'No height',
            profileOf(p).foot?.label ?? 'foot?',
          ].join(' · '),
        ),
    };

    // Tap a box to filter; tap it again to show everyone
    void pick(Availability a) =>
        setState(() => _filter = _filter == a ? null : a);
    GlassFact box(Availability a, String word, {bool green = false}) {
      final n = countAvail(a);
      return GlassFact(
        key: ValueKey('profileBox-${a.name}'),
        number: '$n',
        word: word,
        green: green,
        red: a == Availability.injured && n > 0,
        chosen: filter == a,
        onTap: () => pick(a),
      );
    }

    String? nameOf(String? id) => id == null
        ? null
        : division.where((p) => p.id == id).firstOrNull?.fullName;
    final captain = nameOf(armbands.captainId);
    final vice = nameOf(armbands.viceCaptainId);

    final summary = SummaryCard(
      label: '$teamName · Division',
      big: '$canPlay can play',
      small: 'of ${division.length}',
      watermark: Symbols.badge_rounded,
      colors: AppColors.profilesGradient,
      darkColors: AppColors.darkProfilesGradient,
      pill: captain == null && vice == null
          ? null
          : _Captains(captain: captain, vice: vice),
      glass: [
        box(Availability.available, 'available', green: true),
        box(Availability.injured, 'injured'),
        box(Availability.unavailable, 'unavailable'),
      ],
    );

    final hintStyle = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    final hint = Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
      child: filter == null
          ? Text('Tap a box to show only those players.', style: hintStyle)
          : Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  filter == Availability.available
                      ? 'Showing available players: the ones you can pick '
                            'for a team sheet · '
                      : 'Showing ${filter.label.toLowerCase()} players · ',
                  style: hintStyle,
                ),
                InkWell(
                  onTap: () => setState(() => _filter = null),
                  child: Text(
                    'Show everyone',
                    style: hintStyle.copyWith(
                      color: isDark ? AppColors.darkLink : AppColors.deepBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
    );

    final pills = FilterPills<PositionGroup?>(
      pills: [
        FilterPill(null, 'All', countIn(null)),
        for (final g in PositionGroup.values) FilterPill(g, g.code, countIn(g)),
      ],
      selected: group,
      onChanged: (g) => setState(() => _group = g),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        ResponsiveCenter(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              summary,
              hint,
              pills,
              const SizedBox(height: 12),
              if (searching && inGroup.isNotEmpty)
                SearchFoundLine(
                  count: inGroup.length,
                  query: _search,
                  one: 'player matches',
                  many: 'players match',
                ),
              if (sections.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: searching
                      ? EmptyArt.noMatch(
                          query: _search,
                          message:
                              'No player matches "${_search.trim()}". Search '
                              'by name, player ID or #number.',
                        )
                      : const EmptyArt(
                          title: 'No players here',
                          message:
                              'No players with this availability in this '
                              'position.',
                          icon: Icons.person_search_rounded,
                          tick: false,
                        ),
                )
              else
                PositionRows(
                  sections: sections,
                  cardLine: CardLine.positionAndAge,
                  headingTrailing: headingTrailing,
                  extras: extras,
                  query: _search,
                  // push, so Back returns here (not to the Squad tab)
                  onTap: (player) =>
                      context.push(Routes.teamPlayerProfile(player.id)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "(C) Isaac Ofori · (VC) Kofi Amoah" on the summary card.
class _Captains extends StatelessWidget {
  const _Captains({required this.captain, required this.vice});

  final String? captain;
  final String? vice;

  @override
  Widget build(BuildContext context) {
    Widget band(String word) => Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.ghanaGold,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Text(
        word,
        style: TextStyle(
          fontSize: word.length > 1 ? 7 : 8.5,
          fontWeight: FontWeight.w800,
          color: AppColors.heroDark,
          height: 1,
        ),
      ),
    );
    const name = TextStyle(color: Colors.white, fontSize: 11.5);
    return Wrap(
      spacing: 5,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (captain != null) ...[band('C'), Text(captain!, style: name)],
        if (captain != null && vice != null)
          const Text('·', style: TextStyle(color: Colors.white70)),
        if (vice != null) ...[band('VC'), Text(vice!, style: name)],
      ],
    );
  }
}
