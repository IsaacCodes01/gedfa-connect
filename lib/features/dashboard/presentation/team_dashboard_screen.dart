import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/team_home_cards.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/notifications/data/reminder_repository.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/dashboard/data/team_home_providers.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_header.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/team_home_widgets.dart';
import 'package:gedfa_connect/features/fa/presentation/widgets/suspension_widgets.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/teams/data/correction_request_repository.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/sheet_status.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/sheet_line.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/home_ground_reminder.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/correction_request.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/recent_results_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/season_stats_entry.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/side_pager.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/team_match_day.dart';
import 'package:gedfa_connect/features/fixtures/domain/cup.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/match_day_board.dart';
import 'package:gedfa_connect/features/players/data/player_profile_repository.dart';
import 'package:gedfa_connect/features/suspensions/data/player_suspension_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/live_note.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';

/// The page's widgets: one column on a phone, two on a laptop.
typedef _Content = ({
  List<Widget> phone,
  List<Widget> left,
  List<Widget> right,
});

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the team Home.
final _refreshLists = <ProviderOrFamily>[
  myFixturesProvider,
  myTeamSheetsProvider,
  teamPlayersProvider,
  teamProfilesProvider,
  mySuspensionsProvider,
  clubPaymentsProvider,
  myCorrectionRequestProvider,
  myTeamChangesProvider,
  seasonCupsProvider,
  upcomingScreeningsProvider,
  myNotificationsProvider,
  myAnnouncementsProvider,
  readMarkProvider,
  myHomeGroundProvider,
];

/// Team: the Home tab, the first screen after signing in (TDa, redrawn in
/// HT4; mockup ht-home-screens.html, Team admin). Everything is live from
/// what the team app already reads.
///
/// - Another day: the next match of each side the club has (a swipe page
///   and a pill for each, the soonest first), Needs you, Recent results,
///   Squad, With GEDFA.
/// - Match day: the time until the team sheet locks in the header, then
///   the sheet, who can't play, today's facts; the rest can wait.
class TeamDashboardScreen extends ConsumerStatefulWidget {
  const TeamDashboardScreen({super.key, this.now});

  /// For tests; default: now.
  final DateTime? now;

  @override
  ConsumerState<TeamDashboardScreen> createState() =>
      _TeamDashboardScreenState();
}

class _TeamDashboardScreenState extends ConsumerState<TeamDashboardScreen>
    with RelistenAtLock {
  // Moves the countdown and "in 4 days" on, and a played match off the card
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  DateTime get _now => widget.now ?? DateTime.now();

  /// New for every tap that opens Squad or Fixtures at a place
  int _taps = 0;

  void _openSquad(TeamSide side, {String? show}) =>
      context.open(Routes.teamSquad(side.label, show: show, n: ++_taps));

  @override
  Widget build(BuildContext context) {
    final teamAsync = ref.watch(myTeamProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White status bar icons over the blue header
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: PullToRefresh(
          lists: _refreshLists,
          child: teamAsync.when(
            loading: () =>
                const LoadingView(message: "Getting your team's news…"),
            error: (error, _) => ErrorView(
              message: appErrorMessage(error),
              onRetry: () => ref.invalidate(myTeamProvider),
            ),
            data: (team) => team == null
                ? const EmptyView(
                    icon: AppIcons.teamCrest,
                    title: 'No team linked',
                    message:
                        'Your account is not linked to a team yet. '
                        'Please contact the FA.',
                  )
                : _body(team),
          ),
        ),
      ),
    );
  }

  Widget _body(Team team) {
    final now = _now;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 600;
    final twoColumns = width >= 1000;
    final fixturesAsync = ref.watch(myFixturesProvider);
    final fixtures = fixturesAsync.value ?? const <Fixture>[];
    final sheets =
        ref.watch(myTeamSheetsProvider).value ?? const <String, TeamSheet>{};
    // The club's own age groups everywhere on Home (HT3)
    final groups = team.ageGroups;
    final sides = sidesOf(team.categories, groups);
    final suspension = team.isSuspended ? team.suspension : null;

    final today = matchesToday(fixtures, now);
    final matchDay = today.isNotEmpty;
    final countdown = countdownOf(today, now);
    // The opponent's sheet opens by itself: the first match of today that
    // is still to open (another one may count down in the header already)
    relistenAtLock(
      today
          .where(
            (f) =>
                f.lockedViewsAt
                    ?.add(const Duration(seconds: 10))
                    .isAfter(now) ??
                false,
          )
          .firstOrNull,
    );
    final next = nextOfEachSide(fixtures, now);
    final cards = matchDay ? today : next;
    final needs = _needRows(team, groups, {for (final f in cards) f.id});

    final content = matchDay
        ? _matchDay(team, today, sheets, needs, twoColumns, now)
        : _otherDay(team, sides, fixturesAsync, next, sheets, needs, now);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _header(team, today, countdown, wide, now),
        Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: twoColumns ? 1156 : 720),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                wide ? 28 : 14,
                wide ? 22 : 15,
                wide ? 28 : 14,
                22,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Suspended by the chairman (2.11c, TD3)
                  if (suspension != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: SuspendedBanner(
                        title: 'Your team is suspended',
                        suspension: suspension,
                        message:
                            "You can't add players or play matches until "
                            'the chairman lifts it.',
                      ),
                    ),
                  if (twoColumns)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 7, child: _column(content.left)),
                        const SizedBox(width: 18),
                        Expanded(flex: 5, child: _column(content.right)),
                      ],
                    )
                  else
                    _column(content.phone),
                  const LiveNote(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Season stats: My team | Whole league (Season Stats 2, D).
  List<Widget> _season(Team team) => [
    const DashboardSectionTitle(title: 'Season'),
    SeasonStatsEntry(
      crest: MediaQuery.withNoTextScaling(
        child: TeamLogo(
          label: team.shortName.isNotEmpty
              ? team.shortName
              : initialsFor(team.name),
          color: team.logoColor,
          url: team.logoUrl,
          size: 24,
        ),
      ),
    ),
  ];

  static Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );

  /// Another day: the greeting and one tag. Match day: smaller, with the
  /// countdown board.
  Widget _header(
    Team team,
    List<Fixture> today,
    ({Fixture match, bool toLock})? countdown,
    bool wide,
    DateTime now,
  ) {
    final settings = ref.watch(leagueSettingsProvider).value;
    final open = settings?.playerRegistrationOpen ?? true;
    final f = countdown?.match ?? today.firstOrNull;
    final home = f?.isHome(team.id) ?? false;
    return DashboardHeader(
      refreshLists: _refreshLists,
      wide: wide,
      now: widget.now,
      small: f != null,
      label: f == null
          ? 'GEDFA CONNECT · TEAM'
          : 'MATCH DAY · ${f.competitionLabel.toUpperCase()} · '
                'MATCHDAY ${f.round}',
      crest: TeamLogo(
        label: team.shortName.isNotEmpty
            ? team.shortName
            : initialsFor(team.name),
        color: team.logoColor,
        url: team.logoUrl,
        size: f == null ? 52 : 40,
      ),
      subtitle: f == null
          ? '${team.name} · ${formatShortDate(now)}'
          : '${home ? f.home.name : f.away.name} · '
                '${home ? 'at home, ${f.venue}' : 'away at ${f.venue}'}',
      tags: [
        if (team.isSuspended)
          const HeaderTag(open: false, label: 'Suspended')
        else if (f == null)
          HeaderTag(
            open: open,
            label: open
                ? 'Player registration open'
                : 'Player registration closed',
          ),
      ],
      below: countdown == null
          ? null
          : MatchDayBoard(
              fixture: countdown.match,
              toLock: countdown.toLock,
              now: now,
            ),
    );
  }

  // ---------- Another day ----------

  _Content _otherDay(
    Team team,
    List<TeamSide> sides,
    AsyncValue<List<Fixture>> fixturesAsync,
    List<Fixture> next,
    Map<String, TeamSheet> sheets,
    List<TeamNeedRow> needs,
    DateTime now,
  ) {
    final fixtures = fixturesAsync.value ?? const <Fixture>[];
    final cards = [
      for (final f in next)
        HomeNextMatchCard(
          key: ValueKey('next-${f.id}'),
          fixture: f,
          teamId: team.id,
          now: now,
          onDetails: () => context.open(Routes.teamMatch(f.id)),
          sheetLine: SheetLine(
            status: SheetStatus.of(f, sheets[f.id], now),
            now: now,
            onOpen: () => context.open(Routes.teamSheet(f.id)),
            onView: () => context.open(Routes.teamSheet(f.id, check: true)),
          ),
        ),
    ];
    final title = DashboardSectionTitle(
      title: next.length > 1 ? 'Next matches' : 'Next match',
      trailing: 'All fixtures ›',
      onTap: () => context.open(Routes.teamFixtures),
      top: 2,
    );
    final Widget? none = next.isNotEmpty
        ? null
        : fixturesAsync.hasValue
        ? NoMatchCard(anyMatches: fixtures.isNotEmpty)
        : fixturesAsync.hasError
        ? DashboardCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: LoadProblemLine(
              title: 'Your matches',
              onRetry: () => ref.invalidate(myFixturesProvider),
            ),
          )
        : const LoadingLine(message: 'Getting your matches…');

    // 4d2: a gentle reminder, once we know nothing is filled in
    final ground = ref.watch(myHomeGroundProvider);
    final reminder = [
      if (!team.isSuspended &&
          ground.hasValue &&
          showsHomeGroundReminder(
            ground: ground.value,
            hiddenAt: ref.watch(homeGroundHiddenProvider),
            now: now,
          ))
        HomeGroundReminder(
          onAdd: () => context.open(Routes.teamHomeGround),
          onLater: () => ref.read(homeGroundHiddenProvider.notifier).hide(now),
        ),
    ];

    // Recent results: the pill chosen last on this phone
    final chosen = ref.watch(resultsPillProvider);
    final cups = ref.watch(seasonCupsProvider).value ?? const <Cup>[];
    final results = [
      DashboardSectionTitle(
        title: 'Recent results',
        trailing: 'All results ›',
        onTap: () {
          // Fixtures opens on the side of the pill
          final side = sides.where((s) => s.label == chosen).firstOrNull;
          final view = ref.read(matchViewProvider.notifier);
          if (side?.ageGroup case final group?) {
            view.setAgeGroup(group);
          } else if (chosen != RecentResultsCard.all && sides.isNotEmpty) {
            view.setCompetition(sides.first.category);
          }
          context.open(Routes.teamResults(n: ++_taps));
        },
      ),
      RecentResultsCard(
        fixtures: fixtures,
        sides: sides,
        teamId: team.id,
        cups: {for (final c in cups) c.id: c},
        chosen: chosen,
        onChosen: ref.read(resultsPillProvider.notifier).choose,
        onOpen: (f) => context.open(Routes.teamMatchResult(f.id)),
      ),
    ];

    final need = [
      DashboardSectionTitle(
        title: 'Needs you',
        trailing: needs.isEmpty ? null : '${needs.length} to do',
      ),
      if (needs.isEmpty)
        const TeamCaughtUpCard()
      else
        TeamNeedsCard(rows: needs),
    ];

    List<Widget> squad({required bool wide}) => [
      DashboardSectionTitle(
        title: 'Squad',
        trailing: 'Squad ›',
        onTap: () => context.open(Routes.team),
      ),
      _tiles(team, sides, next, wide, now),
    ];

    final waiting = _waitingRows(team);
    final pinned = ref.watch(pinnedAnnouncementProvider);
    final withGedfa = [
      if (waiting.isNotEmpty || pinned != null)
        const DashboardSectionTitle(title: 'With GEDFA'),
      if (waiting.isNotEmpty)
        FoldedRows(
          icon: Icons.hourglass_top_rounded,
          title: waiting.length == 1
              ? '1 thing waits for the FA'
              : '${waiting.length} things wait for the FA',
          separator: ' · ',
          rows: waiting,
        ),
      if (waiting.isNotEmpty && pinned != null) const SizedBox(height: 10),
      if (pinned != null)
        TeamNeedsCard(
          rows: [
            TeamNeedRow(
              icon: Icons.campaign_rounded,
              tone: AccentTone.gold,
              label: pinned.title,
              detail: pinned.body,
              onTap: () => context.open(Routes.teamAnnouncement(pinned.id)),
            ),
          ],
        ),
    ];

    return (
      phone: [
        title,
        ?none,
        if (cards.isNotEmpty)
          SidePager(
            pages: [
              for (final (i, f) in next.indexed)
                (
                  label:
                      '${sideOf(f).label} · ${formatShortDate(f.kickoffAt!)}',
                  dot: _sheetToDo(f, sheets, now),
                  bad: 0,
                  child: cards[i],
                ),
            ],
          ),
        ...reminder,
        ...need,
        ...results,
        ...squad(wide: false),
        ...withGedfa,
        ..._season(team),
      ],
      // Laptop: every next match at once, two in a row; no swiping
      left: [
        title,
        ?none,
        if (cards.length == 1)
          cards.single
        else
          for (var i = 0; i < cards.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 14),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[i]),
                  const SizedBox(width: 14),
                  Expanded(
                    child: i + 1 < cards.length
                        ? cards[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ...reminder,
        ...squad(wide: true),
      ],
      right: [
        DashboardSectionTitle(
          title: 'Needs you',
          trailing: needs.isEmpty ? null : '${needs.length} to do',
          top: 2,
        ),
        need.last,
        ...results,
        ...withGedfa,
        ..._season(team),
      ],
    );
  }

  static bool _sheetToDo(
    Fixture f,
    Map<String, TeamSheet> sheets,
    DateTime now,
  ) => SheetStatus.of(f, sheets[f.id], now).state == SheetState.notStarted;

  /// Squad: "Can play" and "Not available" are about the Division, or, for
  /// a juvenile club, the age group that plays first.
  Widget _tiles(
    Team team,
    List<TeamSide> sides,
    List<Fixture> next,
    bool wide,
    DateTime now,
  ) {
    final players = ref.watch(teamPlayersProvider).value ?? const [];
    final settings = ref.watch(leagueSettingsProvider).value;
    final side = team.categories.contains(Competition.division)
        ? const TeamSide.division()
        : next.isNotEmpty
        ? sideOf(next.first)
        : sides.firstOrNull ?? const TeamSide.division();
    return TeamGlanceTiles(
      glance: SquadGlance.of(players),
      sides: sides,
      side: side,
      squad: _squadOf(side),
      kickoff: next.where(side.covers).firstOrNull?.kickoffAt,
      now: now,
      maxSquad: settings?.maxSquadSize ?? 30,
      matchdaySquad: settings?.matchdaySquad ?? 18,
      minPlayers: settings?.minPlayers ?? 7,
      wide: wide,
      onOpen: _openSquad,
    );
  }

  SideSquad _squadOf(TeamSide side) => SideSquad.of(
    side,
    ref.watch(teamPlayersProvider).value ?? const [],
    ref.watch(myBansProvider),
    ref.watch(teamProfilesProvider).value ?? const {},
  );

  // ---------- Match day ----------

  _Content _matchDay(
    Team team,
    List<Fixture> today,
    Map<String, TeamSheet> sheets,
    List<TeamNeedRow> needs,
    bool twoColumns,
    DateTime now,
  ) {
    List<Widget> facts(Fixture f, {double top = 20}) => [
      if (now.isBefore(f.kickoffAt!)) ...[
        DashboardSectionTitle(title: 'Today', top: top),
        TodayFacts(
          fixture: f,
          teamId: team.id,
          now: now,
          kits: !TeamMatchDayCard.showsKits(f, sheets[f.id], now),
        ),
      ],
    ];
    List<Widget> match(Fixture f) {
      // Once they play, nobody can be left out any more
      final out = now.isBefore(f.kickoffAt!)
          ? _squadOf(sideOf(f)).out
          : const <PlayerOut>[];
      return [
        TeamMatchDayCard(
          fixture: f,
          teamId: team.id,
          now: now,
          sheet: sheets[f.id],
          hasLast: lastSheetFor(f, sheets.values) != null,
          remindedAt: remindedOf(
            ref.watch(myNotificationsProvider).value ?? const [],
            f.id,
            now,
          ),
        ),
        if (out.isNotEmpty)
          CantPlayToday(
            out: out,
            onAll: () => _openSquad(sideOf(f), show: 'out'),
          ),
      ];
    }

    // Two sides play today: a page each, as on other days
    Widget pages({required bool withFacts}) => SidePager(
      pages: [
        for (final f in today)
          (
            label: '${sideOf(f).label} · ${formatTime(f.kickoffAt!)}',
            dot: _sheetToDo(f, sheets, now),
            bad: 0,
            child: _column([...match(f), if (withFacts) ...facts(f)]),
          ),
      ],
    );

    final later = matchesToCome(
      ref.watch(myFixturesProvider).value ?? const [],
      now,
    ).where((f) => daysTo(f.kickoffAt!, now) > 0).firstOrNull;
    List<Widget> rest({double top = 20}) => [
      if (later != null) ...[
        DashboardSectionTitle(
          title:
              'Next · ${formatShortDate(later.kickoffAt!).substring(0, 3)} '
              '${_dayAndMonth(later.kickoffAt!)}',
          trailing: _capital(countdownLabel(later.kickoffAt!, now)),
          top: top,
        ),
        NextUpCard(fixture: later, teamId: team.id),
      ],
      if (needs.isNotEmpty) ...[
        const SizedBox(height: 10),
        FoldedRows(
          icon: Icons.task_alt_rounded,
          title: needs.length == 1
              ? '1 other thing can wait'
              : '${needs.length} other things can wait',
          rows: needs,
        ),
      ],
    ];

    final single = today.length == 1;
    final playsLater = now.isBefore(today.first.kickoffAt!);
    return (
      phone: [pages(withFacts: true), ...rest(), ..._season(team)],
      left: single ? match(today.single) : [pages(withFacts: true)],
      right: [
        if (single) ...facts(today.single, top: 2),
        ...rest(top: single && playsLater ? 20 : 2),
        ..._season(team),
      ],
    );
  }

  /// "6 January"
  static String _dayAndMonth(DateTime d) {
    final words = formatLongDate(d).split(', ').last.split(' ');
    return '${words[0]} ${words[1]}';
  }

  static String _capital(String s) => s[0].toUpperCase() + s.substring(1);

  /// Waiting on the FA (TDb): what the team sent that the FA hasn't
  /// answered yet. Grey: nothing to do but wait.
  List<TeamNeedRow> _waitingRows(Team team) {
    final players = ref.watch(teamPlayersProvider).value ?? const [];
    final changes = ref.watch(myTeamChangesProvider).value ?? const [];
    final correction = ref.watch(myCorrectionRequestProvider).value;
    final screeningPlanned =
        ref.watch(upcomingScreeningsProvider).value?.isNotEmpty ?? false;
    final uid = team.requestUid;
    final payments = uid == null
        ? const <Payment>[]
        : ref.watch(clubPaymentsProvider(uid)).value ?? const <Payment>[];

    final divisionWaiting = players
        .where((p) => !p.isJuvenile && p.status == ApprovalStatus.pending)
        .length;
    final children = players.where((p) => p.isWaitingForScreening).length;

    TeamNeedRow row(
      IconData icon,
      String label,
      String detail,
      String route, {
      String? short,
    }) => TeamNeedRow(
      icon: icon,
      tone: AccentTone.grey,
      label: label,
      detail: detail,
      short: short ?? label,
      onTap: () => context.open(route),
    );

    return [
      if (divisionWaiting > 0)
        row(
          Icons.person_search_rounded,
          divisionWaiting == 1
              ? '1 new player'
              : '$divisionWaiting new players',
          'The FA checks each one',
          Routes.team,
        ),
      // With a screening day planned, they are in Needs you instead
      if (children > 0 && !screeningPlanned)
        row(
          Icons.child_care_rounded,
          children == 1 ? '1 child' : '$children children',
          'Waiting for the FA to plan a screening day',
          Routes.team,
        ),
      for (final c in changes)
        if (c.isPending)
          row(
            Icons.edit_rounded,
            c.summary,
            c.createdAt == null
                ? 'Asked the FA'
                : 'Asked ${formatDayMonth(c.createdAt!)}',
            Routes.teamClub,
          ),
      for (final p in payments)
        if (p.status == PaymentStatus.waiting)
          row(
            Icons.receipt_long_rounded,
            p.amount == null ? 'Payment' : 'Payment of ${cedis(p.amount!)}',
            [
              p.method.label,
              if (p.createdAt case final at?) formatDayMonth(at),
            ].join(' · '),
            Routes.teamFee,
            short: p.amount == null
                ? 'a payment'
                : 'payment of ${cedis(p.amount!)}',
          ),
      if (correction?.status == CorrectionStatus.sentBack)
        row(
          Icons.assignment_return_rounded,
          'Your correction',
          [
            if (correction!.sentBackAt case final at?)
              'Sent back ${formatDayMonth(at)}',
            'the FA checks it',
          ].join(' · '),
          Routes.team,
          short: 'your correction',
        ),
    ];
  }

  /// "Team sheet for Saturday", "Team sheet for today".
  static String _sheetLabel(Fixture f, DateTime now) {
    final k = f.kickoffAt!;
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(k.year, k.month, k.day).difference(today).inDays;
    final name = day == 0
        ? 'today'
        : day == 1
        ? 'tomorrow'
        : formatLongDate(k).split(',').first;
    return 'Team sheet for $name';
  }

  /// "Needs you" in words, from [teamNeeds].
  /// [shown]: the matches with a card of their own, whose sheet is there.
  List<TeamNeedRow> _needRows(
    Team team,
    List<AgeGroup> groups,
    Set<String> shown,
  ) {
    final players = ref.watch(teamPlayersProvider).value ?? const [];
    final settings = ref.watch(leagueSettingsProvider).value;
    final correction = ref.watch(myCorrectionRequestProvider).value;
    final screening = ref.watch(upcomingScreeningsProvider).value?.firstOrNull;
    final requestUid = team.requestUid;
    final fee = requestUid == null
        ? null
        : ref.watch(feeSummaryProvider(requestUid)).value;
    final asked = correction?.status == CorrectionStatus.asked;

    final needs = teamNeeds(
      categories: team.categories,
      players: players,
      juvenileGroups: groups,
      correctionAsked: asked,
      screeningPlanned: screening != null,
      feeLeft: fee?.left ?? 0,
      feeStarted: fee?.hasStarted ?? true,
      matchdaySquad: settings?.matchdaySquad ?? 18,
      minPlayers: settings?.minPlayers ?? 7,
    );

    void open(String route) => context.open(route);

    // Team sheets first (3.1c, MS1): not started, due within 2 days; red
    // on the day. Only of matches without a card above (HT4).
    final now = _now;
    final sheets = ref.watch(myTeamSheetsProvider).value ?? const {};
    final fixtures = ref.watch(myFixturesProvider).value ?? const <Fixture>[];
    final dueSheets = [
      for (final f in fixtures)
        if (SheetStatus.of(f, sheets[f.id], now) case final s
            when !shown.contains(f.id) && s.needsYou(now))
          (f, s),
    ]..sort((a, b) => a.$2.due!.compareTo(b.$2.due!));

    return [
      for (final (f, s) in dueSheets)
        TeamNeedRow(
          icon: Icons.assignment_outlined,
          tone: s.isDueToday(now) ? AccentTone.red : AccentTone.gold,
          label: _sheetLabel(f, now),
          short: _sheetLabel(f, now).replaceFirst('Team', 'team'),
          detail: [
            'v ${f.opponentOf(team.id).name}',
            if (f.ageGroup case final g?) g.label,
            'due ${formatShortDate(s.due!).substring(0, 3)} '
                '${formatTime(s.due!)}',
            'not started',
          ].join(' · '),
          onTap: () => open(Routes.teamSheet(f.id)),
        ),
      for (final need in needs)
        switch (need.kind) {
          TeamNeedKind.playersSentBack => _sentBackRow(need),
          TeamNeedKind.correctionAsked => TeamNeedRow(
            icon: Icons.edit_note_rounded,
            tone: AccentTone.gold,
            label: 'The FA asked you to correct',
            short: 'a correction',
            detail: [
              correction!.itemsText,
              if (correction.askedAt case final at?)
                'asked ${formatDayMonth(at)}',
            ].join(' · '),
            onTap: () => open(Routes.team),
          ),
          TeamNeedKind.screening => TeamNeedRow(
            icon: Icons.child_care_rounded,
            tone: AccentTone.violet,
            label: 'Screening day ${screening!.dateText}',
            short: 'screening day',
            detail:
                '${need.count == 1 ? '1 child' : '${need.count} children'} '
                'waiting · ${screening.venue}',
            onTap: () => open(Routes.team),
          ),
          TeamNeedKind.feeOwed => TeamNeedRow(
            icon: Icons.payments_rounded,
            tone: need.urgent ? AccentTone.red : AccentTone.gold,
            label: 'Season fee: ${cedis(need.count)} left',
            short: 'season fee',
            detail: fee == null || !fee.hasStarted
                ? 'Nothing paid yet'
                : '${cedis(fee.confirmed)} of ${cedis(fee.fee)} paid',
            onTap: () => open(Routes.teamFee),
          ),
          TeamNeedKind.squadShort => _squadRow(need),
        },
    ];
  }

  /// "Isaac Baah was sent back", with the FA's reason: a tap opens the
  /// player, ready to fix. Several: the Squad, only those.
  TeamNeedRow _sentBackRow(TeamNeed need) {
    final p = need.players.first;
    final one = need.players.length == 1;
    final reason = p.rejectionReason?.trim() ?? '';
    final group = p.ageGroup?.label;
    return TeamNeedRow(
      icon: Icons.undo_rounded,
      tone: AccentTone.red,
      label: one
          ? '${p.fullName} was sent back'
          : '${need.count} players were sent back',
      detail: one
          ? [
              ?group,
              reason.isEmpty ? 'Fix it and send again' : reason,
            ].join(' · ')
          : [for (final p in need.players) p.fullName].join(', '),
      short: one ? '1 player sent back' : '${need.count} players sent back',
      onTap: one
          ? () => context.open(Routes.editPlayer(p.id))
          : () => _openSquad(
              p.ageGroup == null
                  ? const TeamSide.division()
                  : TeamSide.juvenile(p.ageGroup!),
              show: 'rejected',
            ),
    );
  }

  /// "U15: add 2 more players" (blue), or "Can't play yet" (red) with
  /// fewer than `minPlayers`.
  TeamNeedRow _squadRow(TeamNeed need) {
    final r = need.readiness!;
    final group = need.ageGroup;
    String players(int n) => n == 1 ? '1 more player' : '$n more players';
    final add = players(r.canPlay ? r.missing : r.missingToPlay);
    return TeamNeedRow(
      icon: r.canPlay ? Icons.person_add_rounded : Icons.group_off_rounded,
      tone: r.canPlay ? AccentTone.blue : AccentTone.red,
      label: group == null ? 'Add $add' : '${group.label}: add $add',
      detail: r.canPlay
          ? '${r.approved} approved, a full squad is ${r.full}'
          : "Can't play yet: ${r.approved} approved, at least "
                '${r.minimum} needed',
      short: '${group?.label ?? 'Division'} squad',
      onTap: () => _openSquad(
        group == null ? const TeamSide.division() : TeamSide.juvenile(group),
      ),
    );
  }
}
