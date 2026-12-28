import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_header.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/live_note.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/season_stats_entry.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/team_home_widgets.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/domain/referee_home.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/match_day_board.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/referee_home_cards.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the referee Home.
final _refreshLists = <ProviderOrFamily>[
  myAppointmentsProvider,
  seasonFixturesProvider,
  myNotificationsProvider,
  myAnnouncementsProvider,
  readMarkProvider,
];

/// The referee's Home (RD1, redrawn in HT2; mockup ht-home-screens.html).
///
/// - Another day: the next appointment (big kits, mine in the middle),
///   Coming up in date order, My season, From GEDFA.
/// - Match day: the time to kick-off in the header, then what to do now:
///   the steps, the open team sheets, the live log.
/// - After it: the match report comes first until it is sent.
class RefereeHomeScreen extends ConsumerStatefulWidget {
  const RefereeHomeScreen({super.key, this.now});

  /// For tests; default: now.
  final DateTime? now;

  @override
  ConsumerState<RefereeHomeScreen> createState() => _RefereeHomeScreenState();
}

class _RefereeHomeScreenState extends ConsumerState<RefereeHomeScreen>
    with RelistenAtLock {
  /// Moves the countdown and the steps on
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(appUserProvider).value;
    final uid = user?.uid ?? '';
    final now = widget.now ?? DateTime.now();
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 600;
    final mine = ref.watch(myAppointmentsProvider).value ?? const {};
    final fixtures = ref.watch(seasonFixturesProvider).value ?? const [];
    final list = appointmentsOf(uid, mine, fixtures, now);
    final next = list.upcoming.firstOrNull;
    final later = list.upcoming.skip(1).toList();
    final name = (user?.displayName ?? '').trim();

    final stage = next == null
        ? MatchStage.ahead
        : MatchStage.of(next.match, now);
    final matchDay = stage != MatchStage.ahead;
    final cant = next?.officials.cantMake.containsKey(uid) ?? false;
    // The sheets open by themselves while Home is on screen
    if (matchDay) relistenAtLock(next!.match);

    // ---------- My match reports: they come before everything (SR3) ----------
    final duties = ref.watch(myReportDutiesProvider);
    final returned = ref.watch(myReturnedReportsProvider).value ?? const [];
    final byId = {for (final f in fixtures) f.id: f};
    final back = {for (final r in returned) r.report.fixtureId};
    final toDo = <Widget>[
      for (final r in returned)
        if (byId[r.report.fixtureId] case final f?)
          ReportToWriteCard(fixture: f, now: now, returned: r.returnReason),
      for (final r
          in ref.watch(myReturnedCommissionerReportsProvider).value ??
              const <UnreadReport>[])
        if (byId[r.fixtureId] case final f?)
          ReportToWriteCard(
            fixture: f,
            now: now,
            returned: r.sent.returnReason,
            commissioner: true,
          ),
      for (final d in duties)
        ReportToWriteCard(fixture: d.fixture, now: now, duty: d),
    ];
    final sent = <Widget>[
      for (final a in list.played)
        if (a.place == OfficialPlace.referee &&
            a.match.result != null &&
            !a.match.result!.isApproved &&
            !back.contains(a.match.id))
          ReportSentCard(fixture: a.match, now: now),
    ];
    final reports = [
      if (toDo.isNotEmpty || sent.isNotEmpty)
        DashboardSectionTitle(
          title: toDo.isEmpty ? 'Your match report' : 'Needs you',
          top: 2,
        ),
      ..._spaced([...toDo, ...sent.take(2)]),
    ];

    // ---------- The next match ----------
    final twoColumns = width >= 1000;
    // The first title of a column sits right at its top
    final top = reports.isEmpty ? 2.0 : 20.0;
    final rightTop = twoColumns ? 2.0 : 20.0;
    final first = <Widget>[
      if (!matchDay) ...[
        DashboardSectionTitle(title: 'Next appointment', top: top),
        if (next == null)
          const _NoAppointment()
        else if (cant)
          CantMakeItCard(appointment: next, uid: uid, now: now)
        else
          NextAppointmentCard(appointment: next, uid: uid, now: now),
      ] else ...[
        DashboardSectionTitle(title: 'Your match day', top: top),
        if (cant)
          CantMakeItCard(appointment: next!, uid: uid, now: now)
        else
          switch (stage) {
            MatchStage.sheetsOpen => SheetsOpenCard(
              appointment: next!,
              now: now,
            ),
            MatchStage.playing => PlayingCard(
              appointment: next!,
              uid: uid,
              now: now,
            ),
            _ => MatchDaySteps(appointment: next!, uid: uid, now: now),
          },
      ],
    ];
    final packAndCrew = <Widget>[
      if (matchDay && !cant && stage != MatchStage.playing) ...[
        DashboardSectionTitle(title: 'Pack this', top: rightTop),
        DashboardCard(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: BigKits(appointment: next!, lines: false),
        ),
        const DashboardSectionTitle(title: 'With you today'),
        WithYouToday(appointment: next, uid: uid, now: now),
      ],
    ];
    final rest = <Widget>[
      if (matchDay) ...[
        if (later.isNotEmpty) ...[
          const SizedBox(height: 10),
          TeamNeedsCard(rows: [_moreRow(later, now)]),
        ],
      ] else if (later.isNotEmpty) ...[
        DashboardSectionTitle(
          title: 'Coming up',
          top: rightTop,
          trailing: 'All matches ›',
          onTap: () => context.open(Routes.refereeMatches),
        ),
        RefereeComingUpCard(appointments: later.take(3).toList()),
      ],
      if (!matchDay) ...[
        DashboardSectionTitle(
          title: 'My season',
          top: later.isEmpty ? rightTop : 20,
        ),
        MySeasonCard(season: RefereeSeason.of(list.played)),
        const SizedBox(height: 12),
        const SeasonStatsEntry(),
        if (ref.watch(pinnedAnnouncementProvider) case final pinned?) ...[
          const DashboardSectionTitle(title: 'From GEDFA'),
          TeamNeedsCard(
            rows: [
              TeamNeedRow(
                icon: Icons.campaign_rounded,
                tone: AccentTone.gold,
                label: pinned.title,
                detail: pinned.body,
                onTap: () =>
                    context.open(Routes.refereeAnnouncement(pinned.id)),
              ),
            ],
          ),
        ],
      ] else ...[
        // The last thing on a match day
        const DashboardSectionTitle(title: 'Season'),
        const SeasonStatsEntry(),
      ],
    ];

    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    // Laptop: the next match on the left, the rest beside it
    final content = twoColumns
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: column([...reports, ...first])),
              const SizedBox(width: 18),
              Expanded(flex: 5, child: column([...packAndCrew, ...rest])),
            ],
          )
        : column([...reports, ...first, ...packAndCrew, ...rest]);

    final board = matchDay && !cant && stage != MatchStage.playing;
    final count = list.upcoming.length;
    return Scaffold(
      body: PullToRefresh(
        lists: _refreshLists,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DashboardHeader(
              wide: wide,
              now: widget.now,
              refreshLists: _refreshLists,
              label: matchDay
                  ? 'MATCH DAY · '
                        '${next!.match.competitionLabel.toUpperCase()} · '
                        'MATCHDAY ${next.match.round}'
                  : 'GEDFA CONNECT · REFEREE',
              small: matchDay,
              crest: CircleAvatar(
                radius: matchDay ? 20 : 26,
                backgroundColor: AppColors.ink,
                child: Text(
                  name.isEmpty ? 'R' : initialsFor(name),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: matchDay ? 12 : 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              subtitle: !matchDay
                  ? '${formatShortDate(now)} · '
                        '${count == 0
                            ? 'no appointments yet'
                            : count == 1
                            ? '1 appointment coming up'
                            : '$count appointments coming up'}'
                  : cant
                  ? "You told the FA you can't make it"
                  : '${OfficialsRepository.youAre(next!.place)} today',
              tags: const [],
              below: board
                  ? MatchDayBoard(fixture: next!.match, now: now)
                  : null,
            ),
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
                    children: [content, const LiveNote()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "2 more appointments · Next: RUF B v AST B, Wed 6 Jan, 3:30 pm"
  TeamNeedRow _moreRow(List<Appointment> later, DateTime now) {
    final f = later.first.match;
    final k = f.kickoffAt;
    return TeamNeedRow(
      icon: Icons.event_rounded,
      tone: AccentTone.violet,
      label: later.length == 1
          ? '1 more appointment'
          : '${later.length} more appointments',
      detail: [
        'Next: ${f.home.shortName} v ${f.away.shortName}',
        if (k == null)
          'no date yet'
        else ...[
          formatShortDate(k) == formatShortDate(now)
              ? 'today'
              : formatShortDate(k),
          formatTime(k),
        ],
      ].join(', '),
      onTap: () => context.open(Routes.refereeMatches),
    );
  }

  static List<Widget> _spaced(List<Widget> cards) => [
    for (final (i, card) in cards.indexed) ...[
      if (i > 0) const SizedBox(height: 10),
      card,
    ],
  ];
}

class _NoAppointment extends StatelessWidget {
  const _NoAppointment();

  @override
  Widget build(BuildContext context) => DashboardCard(
    padding: const EdgeInsets.all(18),
    child: Text(
      'No appointments yet. When the FA appoints you to a match, it shows '
      'here and in your bell.',
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}
