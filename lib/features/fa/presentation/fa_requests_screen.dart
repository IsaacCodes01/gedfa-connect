import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/utils/team_name_key.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/empty_art.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/notification_bell.dart';
import 'package:gedfa_connect/core/widgets/spotlight.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fa/presentation/widgets/fa_changes_view.dart';
import 'package:gedfa_connect/features/fa/presentation/widgets/fa_corrections_view.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_suggestion.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';
import 'package:gedfa_connect/features/teams/data/correction_request_repository.dart';

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the FA Teams.
final _refreshLists = <ProviderOrFamily>[
  allTeamRequestsProvider,
  allTeamsProvider,
  allCorrectionRequestsProvider,
  allTeamChangesProvider,
];

/// FA home, Teams tab (2.10b; new look MT-b, mockup MT2):
/// - a navy summary card: teams in the league, and glass boxes for new
///   teams waiting, changes waiting and suspended teams (each opens its
///   list);
/// - one pill switch, **New teams | Changes**;
/// - **New teams**: every registration request, in Pending / Rejected /
///   Approved pills, as cards with a coloured edge;
/// - **Changes**: approved teams asking for a change ([FaChangesView]) and
///   the corrections the FA asked for ([FaCorrectionsView]);
/// - search in the app bar: the magnifier floats a search box down.
class FaRequestsScreen extends ConsumerStatefulWidget {
  const FaRequestsScreen({
    super.key,
    this.changes = false,
    this.league = false,
    this.tap,
    this.fromHome = false,
  });

  /// Open on Changes (`/admin?view=changes`, e.g. from the bell)
  final bool changes;

  /// From the Teams tile on Home (HT6): the league's teams (Approved),
  /// with a ring for a moment. [tap] is new for every tap.
  final bool league;
  final String? tap;

  /// Opened from a "Needs you" row on Home: back arrow to Home (2.12a)
  final bool fromHome;

  @override
  ConsumerState<FaRequestsScreen> createState() => _FaRequestsScreenState();
}

class _FaRequestsScreenState extends ConsumerState<FaRequestsScreen> {
  late bool _changes = widget.changes;

  /// "New teams" is lit only after the FA chooses it (or the Pending
  /// pill), not by itself; Rejected and Approved turn it off (Isaac,
  /// 21 Dec 2026).
  bool _newChosen = false;
  late ApprovalStatus _tab = widget.league
      ? ApprovalStatus.approved
      : ApprovalStatus.pending;
  bool _searching = false;
  String _search = '';

  /// MT-k: the teams the search finds, for the card under the box. Filled
  /// while the page builds its list (a new list each build).
  var _found = <SearchSuggestion>[];

  @override
  void didUpdateWidget(FaRequestsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The tab keeps this screen alive; a new link (the bell) still decides
    if (widget.changes != oldWidget.changes) _changes = widget.changes;
    if (widget.league && widget.tap != oldWidget.tap) {
      _changes = false;
      _newChosen = false;
      _tab = ApprovalStatus.approved;
    }
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _search = '';
    // The search looks through the teams, so it shows New teams
    if (_searching) _changes = false;
  });

  @override
  Widget build(BuildContext context) {
    _found = [];
    final requestsAsync = ref.watch(allTeamRequestsProvider);

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Teams',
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
          open: _searching,
          hint: 'Search by team, short name or town',
          onChanged: (value) => setState(() {
            _search = value;
            _changes = false;
          }),
          onClose: _toggleSearch,
          suggestions: _found,
          noMatchHint: 'Search by team, short name or town.',
          child: requestsAsync.when(
            data: _body,
            loading: () => const SkeletonList(message: 'Getting the requests…'),
            error: (error, _) => ErrorView(
              message: appErrorMessage(error),
              onRetry: () => ref.invalidate(allTeamRequestsProvider),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(List<TeamRequest> all) {
    int countOf(ApprovalStatus status) =>
        all.where((request) => request.status == status).length;

    final teamList = ref.watch(allTeamsProvider).value ?? const <Team>[];
    final changesWaiting = ref.watch(faChangesWaitingCountProvider);
    final pending = countOf(ApprovalStatus.pending);

    final summary = SummaryCard(
      label: 'Season ${Season.label(Season.current)}',
      big: '${teamList.length} ${teamList.length == 1 ? 'team' : 'teams'}',
      small: 'in the league',
      watermark: AppIcons.teamCrest,
      glass: [
        GlassFact(
          number: '$pending',
          word: 'new teams',
          gold: pending > 0,
          onTap: () => setState(() {
            _changes = false;
            _newChosen = true;
            _tab = ApprovalStatus.pending;
          }),
        ),
        GlassFact(
          number: '$changesWaiting',
          word: 'changes',
          gold: changesWaiting > 0,
          onTap: () => setState(() => _changes = true),
        ),
        GlassFact(
          number: '${teamList.where((t) => t.isSuspended).length}',
          word: 'suspended',
          arrow: true,
          // Its own page: the teams suspended now
          onTap: () => context.open(Routes.adminSuspendedTeams),
        ),
      ],
    );

    final viewSwitch = PillSwitch<bool?>(
      options: [
        PillSwitchOption(
          false,
          'New teams',
          icon: AppIcons.teamCrest,
          count: pending,
        ),
        PillSwitchOption(
          true,
          'Changes',
          icon: Icons.edit_note_rounded,
          count: changesWaiting,
        ),
      ],
      // null = neither lit until the FA chooses one
      selected: _changes ? true : (_newChosen ? false : null),
      onChanged: (changes) => setState(() {
        _changes = changes ?? false;
        _newChosen = changes == false;
        if (changes == false) _tab = ApprovalStatus.pending;
      }),
    );

    final List<Widget> content;
    if (_changes) {
      // What the FA asked teams to correct (2.11b), then the changes
      content = const [FaCorrectionsView(), FaChangesView()];
    } else {
      content = _newTeams(all, countOf);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        ResponsiveCenter(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              summary,
              const SizedBox(height: 14),
              viewSwitch,
              const SizedBox(height: 12),
              ...content,
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _newTeams(
    List<TeamRequest> all,
    int Function(ApprovalStatus) countOf,
  ) {
    // Approved teams may have a new name or short name (2.10c)
    final teams = {
      for (final team in ref.watch(allTeamsProvider).value ?? const <Team>[])
        team.id: team,
    };
    final shown = all.where((request) {
      if (request.status != _tab) return false;
      final team = teams[teamNameKey(request.teamName)];
      return matchesSearch(_search, [
        request.teamName,
        request.town,
        request.shortName,
        ?team?.name,
        ?team?.shortName,
      ]);
    }).toList();

    // Pending: oldest first (first come, first served).
    // Rejected and approved: most recently changed first.
    DateTime when(TeamRequest r) =>
        r.updatedAt ?? r.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    shown.sort(
      _tab == ApprovalStatus.pending
          ? (a, b) => when(a).compareTo(when(b))
          : (a, b) => when(b).compareTo(when(a)),
    );

    final hint = switch (_tab) {
      ApprovalStatus.pending => 'Oldest first. Open a request to check it.',
      ApprovalStatus.rejected => 'Waiting for the club to fix and send again.',
      ApprovalStatus.approved => 'These clubs are now teams in the league.',
    };
    final searching = _search.trim().isNotEmpty;
    if (searching) {
      _found.addAll([
        for (final request in shown)
          teamSuggestion(
            name:
                teams[teamNameKey(request.teamName)]?.name ?? request.teamName,
            color:
                teams[teamNameKey(request.teamName)]?.logoColor ??
                request.logoColor,
            url:
                teams[teamNameKey(request.teamName)]?.logoUrl ??
                request.logoUrl,
            subtitle: [request.shortName, request.town].join(' · '),
            onTap: () => context.open(Routes.adminRequest(request.uid)),
          ),
      ]);
    }

    return [
      Spotlight(
        key: ValueKey(widget.tap),
        on: widget.league,
        child: FilterPills<ApprovalStatus>(
          pills: [
            // The mockup's order: what needs you, what went back, the league
            for (final status in const [
              ApprovalStatus.pending,
              ApprovalStatus.rejected,
              ApprovalStatus.approved,
            ])
              FilterPill(
                status,
                _tabLabel(status),
                countOf(status),
                // Gold number = waiting for the FA
                status == ApprovalStatus.pending,
              ),
          ],
          selected: _tab,
          onChanged: (status) => setState(() {
            _tab = status;
            _newChosen = status == ApprovalStatus.pending;
          }),
        ),
      ),
      const SizedBox(height: 12),
      if (shown.isEmpty)
        searching
            // The floating card under the search box says so
            ? const SizedBox.shrink()
            : EmptyArt(
                title: _tab == ApprovalStatus.pending
                    ? 'No pending requests'
                    : 'No ${_tabLabel(_tab).toLowerCase()} teams',
                message: _tab == ApprovalStatus.pending
                    ? "You're all caught up. New team registrations will "
                          'appear here.'
                    : 'Nothing here yet.',
              )
      else ...[
        if (searching)
          SearchFoundLine(
            count: shown.length,
            query: _search,
            one: 'team matches',
            many: 'teams match',
          )
        else
          LineTitle(hint),
        for (final request in shown) ...[
          _RequestCard(
            request: request,
            query: _search,
            onTap: () => context.open(Routes.adminRequest(request.uid)),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }

  static String _tabLabel(ApprovalStatus status) => switch (status) {
    ApprovalStatus.pending => 'Pending',
    ApprovalStatus.rejected => 'Rejected',
    ApprovalStatus.approved => 'Approved',
  };
}

/// What a request's card says on the right, and the colour of its edge.
({String label, PillTone tone, CardEdge edge}) requestLook({
  required ApprovalStatus status,
  required DateTime? sentAt,
  required DateTime now,
  bool suspended = false,
  String? previousName,
}) {
  switch (status) {
    case ApprovalStatus.pending:
      final days = sentAt == null ? 0 : daysBetween(sentAt, now);
      return (
        label: days <= 0
            ? 'New today'
            : 'Waiting $days ${days == 1 ? 'day' : 'days'}',
        tone: PillTone.gold,
        edge: CardEdge.waiting,
      );
    case ApprovalStatus.rejected:
      return (label: 'Rejected', tone: PillTone.red, edge: CardEdge.bad);
    case ApprovalStatus.approved:
      if (suspended) {
        return (label: 'Suspended', tone: PillTone.red, edge: CardEdge.bad);
      }
      if (previousName != null) {
        return (
          label: 'Previously $previousName',
          tone: PillTone.gold,
          edge: CardEdge.done,
        );
      }
      return (
        label: 'In the league',
        tone: PillTone.green,
        edge: CardEdge.done,
      );
  }
}

/// Whole days from [from] to [to], by the calendar (not 24-hour blocks).
int daysBetween(DateTime from, DateTime to) {
  final a = from.toLocal();
  final b = to.toLocal();
  return DateTime(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime(a.year, a.month, a.day)).inDays;
}

/// One request in the list (MT2): a rounded-square logo, the name, short
/// name · town (· when), Division / Juvenile tags, the rejection reason,
/// and on the right a status pill and ›. The left edge says what it needs.
///
/// Approved: the team as it is NOW (after any approved changes), with
/// "Previously …" when it was renamed (2.10c).
class _RequestCard extends ConsumerWidget {
  const _RequestCard({
    required this.request,
    required this.query,
    required this.onTap,
  });

  final TeamRequest request;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final reason = request.rejectionReason;
    final sentAt = request.createdAt ?? request.updatedAt;
    final changedAt = request.updatedAt ?? request.createdAt;
    final isPending = request.status == ApprovalStatus.pending;

    final current = request.status == ApprovalStatus.approved
        ? ref.watch(
            currentTeamProvider((
              teamId: teamNameKey(request.teamName),
              registeredName: request.teamName,
            )),
          )
        : null;
    final team = current?.team;
    final name = team?.name ?? request.teamName;
    final competitions = team?.categories ?? request.categories;

    final look = requestLook(
      status: request.status,
      sentAt: sentAt,
      now: DateTime.now(),
      suspended: team?.isSuspended ?? false,
      previousName: current?.previousName,
    );
    final small = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);

    return EdgeCard(
      edge: look.edge,
      onTap: onTap,
      child: Row(
        children: [
          TeamLogo(
            label: initialsFor(name),
            color: team?.logoColor ?? request.logoColor,
            url: team?.logoUrl ?? request.logoUrl,
            size: 46,
            square: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HighlightText(
                  name,
                  query: query,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                HighlightText(
                  '${team?.shortName ?? request.shortName} · '
                  '${team?.town ?? request.town}'
                  '${isPending || changedAt == null ? '' : ' · ${_relative(changedAt)}'}',
                  query: query,
                  style: small,
                  maxLines: 2,
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    if (competitions.contains(Competition.division))
                      const TonePill(
                        'Division',
                        PillTone.teal,
                        icon: AppIcons.teamCrest,
                      ),
                    if (competitions.contains(Competition.juvenile))
                      const TonePill(
                        'Juvenile',
                        PillTone.violet,
                        icon: Icons.child_care_rounded,
                      ),
                  ],
                ),
                if (request.status == ApprovalStatus.rejected &&
                    reason != null &&
                    reason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_rounded, size: 14, color: scheme.error),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          reason,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: scheme.error),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TonePill(look.label, look.tone),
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

  /// "Today", "Yesterday", "3 days ago", then the date.
  static String _relative(DateTime date) {
    final days = daysBetween(date, DateTime.now());
    if (days <= 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return '$days days ago';
    return formatDate(date.toLocal());
  }
}
