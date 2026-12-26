import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/notification_bell.dart';
import 'package:gedfa_connect/core/widgets/spotlight.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/fa/presentation/widgets/suspension_widgets.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/notifications/presentation/pinned_announcement_card.dart';
import 'package:gedfa_connect/features/players/data/player_profile_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/division_juveniles_card.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/player_suggestion.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/position_rows.dart';
import 'package:gedfa_connect/features/screening/presentation/widgets/screening_card.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/suspensions/data/player_suspension_repository.dart';
import 'package:gedfa_connect/features/suspensions/domain/player_suspension.dart';
import 'package:gedfa_connect/features/teams/data/correction_request_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/correction_banner.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the Squad.
final _refreshLists = <ProviderOrFamily>[
  teamPlayersProvider,
  myCorrectionRequestProvider,
  mySuspensionsProvider,
  myFixturesProvider,
  teamProfilesProvider,
];

/// Which players the summary card's boxes show (MT-i): tap a box to show
/// only those, tap it again to show everyone.
enum SquadFilter {
  approved,
  pending,
  rejected,
  suspended,

  /// Opened from Home's tiles (HT4), without a box of their own: approved
  /// and free to play; suspended, injured or unavailable.
  ready,
  out;

  /// "Showing pending players"
  String word({required bool juvenile}) => switch (this) {
    approved => 'approved',
    pending => juvenile ? 'screening' : 'pending',
    rejected => juvenile ? 'not passed' : 'rejected',
    suspended => 'suspended',
    ready => 'free',
    out => 'not available',
  };

  /// Is [p] in this box? [bans] = the team's suspended players by ID;
  /// [profiles] say who is injured or unavailable.
  bool keeps(
    Player p,
    Map<String, BanStatus> bans, [
    Map<String, PlayerProfile> profiles = const {},
  ]) => switch (this) {
    approved => p.status == ApprovalStatus.approved,
    pending => p.status == ApprovalStatus.pending,
    rejected => p.status == ApprovalStatus.rejected,
    suspended => bans.containsKey(p.id),
    ready => p.isApproved && PlayerOut.of(p, bans, profiles) == null,
    out => PlayerOut.of(p, bans, profiles) != null,
  };
}

/// The team's Squad tab (MT-i, mockup MT5): the club's square logo in the
/// app bar with the 🔍 search, Division | Juvenile, a summary card whose
/// four boxes are the filters, the players by position on photo cards, and
/// the blue "Add player" pill.
class TeamHomeScreen extends ConsumerStatefulWidget {
  const TeamHomeScreen({super.key, this.side, this.show, this.opened});

  /// Opened from Home (HT4): the side ("Division", "U15"), only these
  /// players, and a number that is new for every tap.
  final String? side;
  final SquadFilter? show;
  final String? opened;

  @override
  ConsumerState<TeamHomeScreen> createState() => _TeamHomeScreenState();
}

class _TeamHomeScreenState extends ConsumerState<TeamHomeScreen> {
  Competition? _competition; // null = the team's first competition
  AgeGroup? _chosenGroup; // Juvenile tab (2.14); null = the youngest

  /// The age group shown: always one the club has entered (HT3)
  AgeGroup get _ageGroup {
    final groups = ref.read(myTeamProvider).value?.ageGroups ?? const [];
    return groups.contains(_chosenGroup)
        ? _chosenGroup!
        : groups.firstOrNull ?? AgeGroup.u13;
  }

  SquadFilter? _filter; // null = show everyone
  bool _searching = false;
  String _search = '';

  /// The tap on Home that is still lit up (the gold ring), if any
  String? _lit;

  @override
  void initState() {
    super.initState();
    _openAt();
  }

  @override
  void didUpdateWidget(TeamHomeScreen old) {
    super.didUpdateWidget(old);
    if (widget.opened != old.opened) _openAt();
  }

  void _openAt() {
    final side = widget.side;
    if (widget.opened == null || side == null) return;
    _chosenGroup = AgeGroup.fromString(side);
    _competition = _chosenGroup == null
        ? Competition.division
        : Competition.juvenile;
    _filter = widget.show;
    _searching = false;
    _search = '';
    _lit = widget.opened;
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _search = '';
  });

  void _addPlayer({bool juvenile = false}) {
    // Suspended by the chairman (2.11c): no adding players
    if (ref.read(myTeamProvider).value?.isSuspended ?? false) {
      AppToast.warning(context, suspendedMessage);
      return;
    }
    // The FA can close player registration (2.13d)
    final open =
        ref.read(leagueSettingsProvider).value?.playerRegistrationOpen ?? true;
    if (!open) {
      AppToast.warning(
        context,
        'Player registration is closed. The FA will open it again.',
      );
      return;
    }
    context.open(
      juvenile ? Routes.addJuvenilePlayer(_ageGroup.label) : Routes.addPlayer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final teamAsync = ref.watch(myTeamProvider);

    return teamAsync.when(
      loading: () =>
          const Scaffold(body: LoadingView(message: 'Getting your squad…')),
      error: (error, _) => Scaffold(
        appBar: const GedfaAppBar(title: 'My team'),
        body: ErrorView(
          message: appErrorMessage(error),
          onRetry: () => ref.invalidate(myTeamProvider),
        ),
      ),
      data: (team) {
        if (team == null) {
          return Scaffold(
            appBar: const GedfaAppBar(title: 'My team'),
            body: const EmptyView(
              icon: AppIcons.teamCrest,
              title: 'No team linked',
              message:
                  'Your account is not linked to a team yet. '
                  'Please contact the FA.',
            ),
          );
        }
        return _buildForTeam(team);
      },
    );
  }

  Widget _buildForTeam(Team team) {
    final competition =
        _competition != null && team.categories.contains(_competition)
        ? _competition!
        : Competition.values.firstWhere(team.categories.contains);
    final isDivision = competition == Competition.division;

    final squadCount =
        ref
            .watch(teamPlayersProvider)
            .value
            ?.where((p) => p.category == competition)
            .length ??
        0;
    // MT-k: the players that match float under the search box
    final bans = ref.watch(myBansProvider);
    final profiles =
        ref.watch(teamProfilesProvider).value ??
        const <String, PlayerProfile>{};
    final found = !_searching || _search.trim().isEmpty
        ? const <SearchSuggestion>[]
        : [
            for (final p
                in (ref.watch(teamPlayersProvider).value ?? const <Player>[])
                    .where(
                      (p) =>
                          p.category == competition &&
                          (isDivision || p.ageGroup == _ageGroup) &&
                          (_filter?.keeps(p, bans, profiles) ?? true) &&
                          p.matches(_search),
                    )
                    .toList()
                  ..sort((a, b) => a.fullName.compareTo(b.fullName)))
              playerSuggestion(
                p,
                onTap: () => context.open(Routes.player(p.id)),
              ),
          ];
    final addLabel = isDivision
        ? 'Add player'
        : 'Add ${_ageGroup.label} player';
    void add() => _addPlayer(juvenile: !isDivision);

    // Suspended (2.11c): the button greys out like a closed registration
    final suspension = team.isSuspended ? team.suspension : null;
    final registrationOpen =
        ref.watch(leagueSettingsProvider).value?.playerRegistrationOpen ?? true;
    final playersOpen = registrationOpen && suspension == null;

    final viewSwitch = team.hasBoth
        ? PillSwitch<Competition>(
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
            selected: competition,
            onChanged: (value) => setState(() {
              _competition = value;
              _filter = null;
              _lit = null;
            }),
          )
        : null;

    return Scaffold(
      appBar: GedfaAppBar(
        // Juvenile tab of a club in both: "Royal Unique FC B" (or the
        // juvenile side's own name), as in its juvenile matches
        title: team.sideName(competition),
        subtitle: [
          team.sideShortName(competition),
          team.town,
        ].where((part) => part.isNotEmpty).join(' · '),
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: TeamLogo(
              label: initialsFor(team.name),
              color: team.logoColor,
              url: team.logoUrl,
              size: 34,
              square: true,
            ),
          ),
        ),
        actions: [
          if (squadCount > 0)
            SearchToggleButton(open: _searching, onPressed: _toggleSearch),
          RefreshButton(lists: _refreshLists),
          const NotificationBell(),
        ],
      ),
      floatingActionButton: squadCount == 0
          ? null
          : playersOpen
          ? PageFab(
              icon: Icons.person_add_alt_1_rounded,
              label: addLabel,
              onPressed: add,
            )
          // Greyed out; a tap explains why
          : _OffFab(
              icon: suspension == null
                  ? Icons.lock_outline_rounded
                  : Icons.block_rounded,
              label: suspension == null ? 'Registration closed' : addLabel,
              onPressed: add,
            ),
      body: PullToRefresh(
        lists: _refreshLists,
        child: FloatingSearchLayout(
          open: _searching,
          hint: 'Name, player ID or #number',
          onChanged: (value) => setState(() => _search = value),
          onClose: _toggleSearch,
          suggestions: found,
          noMatchHint: 'Search by name, player ID or #number.',
          child: _SquadBody(
            team: team,
            competition: competition,
            top: [
              // FA's pinned announcement (2.7), if any
              const PinnedAnnouncementCard(),
              // Suspended by the chairman (2.11c, C2)
              if (suspension != null) ...[
                SuspendedBanner(
                  title: '${team.name} is suspended',
                  suspension: suspension,
                  message: 'Contact the FA.',
                ),
                const SizedBox(height: 12),
              ],
              // The FA asked for a correction (2.11b)
              const _CorrectionSlot(),
              if (viewSwitch != null) ...[
                viewSwitch,
                const SizedBox(height: 12),
              ],
            ],
            ageGroup: _ageGroup,
            onAgeGroupChanged: (group) => setState(() {
              _chosenGroup = group;
              _filter = null;
              _lit = null;
            }),
            filter: _filter,
            onFilterChanged: (filter) => setState(() {
              _filter = filter;
              _lit = null;
            }),
            profiles: profiles,
            lit: _lit,
            search: _search,
            closed: !registrationOpen && suspension == null,
            onAddPlayer: add,
          ),
        ),
      ),
    );
  }
}

class _SquadBody extends ConsumerWidget {
  const _SquadBody({
    required this.team,
    required this.competition,
    required this.top,
    required this.ageGroup,
    required this.onAgeGroupChanged,
    required this.filter,
    required this.onFilterChanged,
    required this.profiles,
    required this.lit,
    required this.search,
    required this.closed,
    required this.onAddPlayer,
  });

  final Team team;
  final Competition competition;

  /// Above everything: the announcement, banners and the switch.
  final List<Widget> top;

  /// Juvenile: the age group pill (U13 / U15 / U17).
  final AgeGroup ageGroup;
  final ValueChanged<AgeGroup> onAgeGroupChanged;

  /// Which box is chosen (null = show everyone).
  final SquadFilter? filter;
  final ValueChanged<SquadFilter?> onFilterChanged;
  final Map<String, PlayerProfile> profiles;

  /// Opened from a tile on Home: the players get the gold ring.
  final String? lit;
  final String search;

  /// The FA closed player registration (2.13d): the grey card.
  final bool closed;
  final VoidCallback onAddPlayer;

  Widget _page(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
    children: [
      ResponsiveCenter(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...top, ...children],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playersAsync = ref.watch(teamPlayersProvider);
    final isDivision = competition == Competition.division;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    return playersAsync.when(
      loading: () => const SkeletonList(message: 'Getting your squad…'),
      error: (error, _) => ErrorView(
        message: appErrorMessage(error),
        onRetry: () => ref.invalidate(teamPlayersProvider),
      ),
      data: (allPlayers) {
        final competitionPlayers = allPlayers
            .where((p) => p.category == competition)
            .toList();
        // Juvenile: one age group at a time (board J1)
        final squad = isDivision
            ? competitionPlayers
            : competitionPlayers.where((p) => p.ageGroup == ageGroup).toList();
        final ageTabs = isDivision
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilterPills<AgeGroup>(
                  pills: [
                    for (final g in team.ageGroups)
                      FilterPill(
                        g,
                        g.label,
                        competitionPlayers.where((p) => p.ageGroup == g).length,
                      ),
                  ],
                  selected: ageGroup,
                  onChanged: onAgeGroupChanged,
                ),
              );
        // Juvenile: the screening day under the summary card (MT5)
        final screening = isDivision
            ? null
            : ScreeningCards(
                waiting: {
                  for (final g in team.ageGroups)
                    g: competitionPlayers
                        .where(
                          (p) => p.ageGroup == g && p.isWaitingForScreening,
                        )
                        .length,
                },
              );

        // No players yet: the picture and one blue pill
        if (squad.isEmpty) {
          return _page([
            ?ageTabs,
            ?screening,
            const SizedBox(height: 12),
            EmptyArt(
              icon: Symbols.groups_3_rounded,
              tick: false,
              title: isDivision
                  ? 'Build your squad'
                  : 'No ${ageGroup.label} players yet',
              message: isDivision
                  ? 'Add your players with a photo and their details. The FA '
                        'checks each one; approved players can be picked for '
                        'team sheets.'
                  : "Add them now. They wait for the FA's screening day, "
                        'where each child is checked in person.',
            ),
            const SizedBox(height: 14),
            Center(
              child: FilledButton.icon(
                onPressed: onAddPlayer,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  shape: const StadiumBorder(),
                  backgroundColor: AppColors.deepBlue,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  isDivision
                      ? 'Add your first player'
                      : 'Add ${ageGroup.label} player',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ]);
        }

        final bans = ref.watch(myBansProvider);
        final armbands =
            ref.watch(armbandsProvider(competition.name)).value ??
            const Armbands();
        final settings = ref.watch(leagueSettingsProvider).value;
        final ready = settings?.matchdaySquad ?? 18;
        int count(ApprovalStatus s) => squad.where((p) => p.status == s).length;
        final approved = count(ApprovalStatus.approved);
        final pending = count(ApprovalStatus.pending);
        final rejected = count(ApprovalStatus.rejected);
        final banned = squad.where((p) => bans.containsKey(p.id)).length;
        // Sent back to correct (a child not eligible can't be corrected)
        final toCorrect = squad
            .where((p) => p.status == ApprovalStatus.rejected && !p.notEligible)
            .length;

        bool inFilter(Player p) => filter?.keeps(p, bans, profiles) ?? true;
        final shown = squad
            .where(inFilter)
            .where((p) => p.matches(search))
            .toList();
        final searching = search.trim().isNotEmpty;

        /// A box shows only those players; tapped again, everyone.
        void pick(SquadFilter f) => onFilterChanged(filter == f ? null : f);
        GlassFact box(
          SquadFilter f,
          int n,
          String word, {
          bool gold = false,
          bool red = false,
          bool green = false,
        }) => GlassFact(
          key: ValueKey('squadBox-${f.name}'),
          number: '$n',
          word: word,
          gold: gold,
          red: red,
          green: green,
          chosen: filter == f,
          onTap: () => pick(f),
        );

        final summary = SummaryCard(
          label: isDivision
              ? '${team.sideName(competition)} · Division'
              : '${team.sideName(competition)} · Juvenile ${ageGroup.label}',
          big: squad.length == 1 ? '1 player' : '${squad.length} players',
          small: 'of ${settings?.maxSquadSize ?? 30}',
          watermark: AppIcons.teamCrest,
          colors: isDivision ? null : AppColors.violetGradient,
          pill: _ReadyBar(approved: approved, ready: ready),
          glass: [
            box(SquadFilter.approved, approved, 'approved', green: true),
            box(
              SquadFilter.pending,
              pending,
              isDivision ? 'pending' : 'screening',
              gold: pending > 0,
            ),
            box(
              SquadFilter.rejected,
              rejected,
              isDivision ? 'rejected' : 'not passed',
              red: rejected > 0,
            ),
            box(SquadFilter.suspended, banned, 'suspended', red: banned > 0),
          ],
        );

        final hintStyle = TextStyle(
          fontSize: 11,
          color: scheme.onSurfaceVariant,
        );
        final hint = Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
          child: filter == null
              ? Text('Tap a box to show only those players.', style: hintStyle)
              : Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Showing ${filter!.word(juvenile: !isDivision)} '
                      'players · ',
                      style: hintStyle,
                    ),
                    InkWell(
                      onTap: () => onFilterChanged(null),
                      child: Text(
                        'Show everyone',
                        style: hintStyle.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkLink
                              : AppColors.deepBlue,
                        ),
                      ),
                    ),
                  ],
                ),
        );

        return _page([
          ?ageTabs,
          summary,
          if (screening != null) ...[const SizedBox(height: 12), screening],
          hint,
          if (closed) ...[const _ClosedCard(), const SizedBox(height: 12)],
          // Players to correct need the team's attention
          if (toCorrect > 0 && filter == null && !searching) ...[
            _CorrectCard(
              count: toCorrect,
              onTap: () => onFilterChanged(SquadFilter.rejected),
            ),
            const SizedBox(height: 4),
          ],
          if (searching && shown.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${shown.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    TextSpan(
                      text: shown.length == 1
                          ? ' player matches "${search.trim()}"'
                          : ' players match "${search.trim()}"',
                    ),
                  ],
                ),
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          // Nothing found: the floating card under the search box says so
          if (shown.isEmpty)
            searching
                ? const SizedBox.shrink()
                : EmptyArt(
                    title:
                        'No ${filter?.word(juvenile: !isDivision) ?? ''} '
                        'players',
                    message: switch (filter) {
                      SquadFilter.ready ||
                      SquadFilter.out => 'Tap Show everyone to see the squad.',
                      _ => 'Tap the box again to show everyone.',
                    },
                    icon: Icons.person_search_rounded,
                    tick:
                        filter == SquadFilter.pending ||
                        filter == SquadFilter.rejected ||
                        filter == SquadFilter.suspended ||
                        filter == SquadFilter.out,
                  )
          else
            Spotlight(
              key: ValueKey('squad-$lit'),
              on: lit != null,
              child: PositionRows(
                sections: sectionsByGroup(shown, isDark: isDark),
                cardLine: CardLine.squad,
                query: search,
                onTap: (player) => context.open(Routes.player(player.id)),
                // The gold C / VC (set on Profiles) and, suspended by the
                // FA (3.1e1, SP3), the red strip
                extras: {
                  for (final p in shown)
                    p.id: CardExtra(
                      badge: armbands.badgeFor(p.id),
                      banLeft: bans[p.id]?.left,
                    ),
                },
              ),
            ),
          // 3.1d1: a club in both competitions names up to 7 juveniles
          if (isDivision && team.hasBoth && filter == null && !searching) ...[
            const SizedBox(height: 16),
            DivisionJuvenilesCard(team: team, players: allPlayers),
          ],
        ]);
      },
    );
  }
}

/// Under the summary card's number: a thin green bar to match-ready and
/// "10 more to match-ready (18)", or "Match-ready".
class _ReadyBar extends StatelessWidget {
  const _ReadyBar({required this.approved, required this.ready});

  final int approved;
  final int ready;

  @override
  Widget build(BuildContext context) {
    final left = ready - approved;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ready == 0 ? 1 : (approved / ready).clamp(0, 1),
              minHeight: 6,
              backgroundColor: AppColors.glassWhite,
              color: AppColors.darkGreen,
            ),
          ),
        ),
        const SizedBox(width: 8),
        // At most 3/4 of the line; smaller words before they are cut
        Flexible(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              left <= 0 ? 'Match-ready' : '$left more to match-ready ($ready)',
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
        ),
      ],
    );
  }
}

/// "1 player needs correcting · Open the player to read the FA's reason."
/// A tap shows only those players.
class _CorrectCard extends StatelessWidget {
  const _CorrectCard({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: EdgeCard(
        edge: CardEdge.bad,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: isDark
                  ? AppColors.darkRejectedBg
                  : AppColors.rejectedBg,
              child: Icon(
                Icons.error_outline_rounded,
                size: 20,
                color: isDark
                    ? AppColors.darkRejectedText
                    : AppColors.rejectedText,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    count == 1
                        ? '1 player needs correcting'
                        : '$count players need correcting',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    "Open the player to read the FA's reason.",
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
      ),
    );
  }
}

/// The grey card when the FA closed player registration (2.13d).
class _ClosedCard extends StatelessWidget {
  const _ClosedCard();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkTrack : AppColors.track,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Registration is closed. ',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const TextSpan(
                    text:
                        'The FA has closed adding new players for now. You '
                        'can still correct players the FA sent back.',
                  ),
                ],
              ),
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The grey "Registration closed" pill at the bottom; a tap explains why.
class _OffFab extends StatelessWidget {
  const _OffFab({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return FloatingActionButton.extended(
      onPressed: onPressed,
      elevation: 0,
      highlightElevation: 0,
      backgroundColor: isDark ? AppColors.darkTrack : AppColors.track,
      foregroundColor: scheme.onSurfaceVariant,
      shape: StadiumBorder(
        side: BorderSide(
          color: isDark ? AppColors.darkCardBorder : AppColors.cardBorder,
        ),
      ),
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// The yellow banner, or nothing (no gap) when the FA asked for nothing.
class _CorrectionSlot extends ConsumerWidget {
  const _CorrectionSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(myCorrectionRequestProvider).value;
    if (request == null || !request.isOpen) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: CorrectionBanner(),
    );
  }
}
