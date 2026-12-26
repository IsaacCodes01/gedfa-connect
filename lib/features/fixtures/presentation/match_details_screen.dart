import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/spotlight.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/open_link.dart';
import 'package:gedfa_connect/core/widgets/flag_stripe.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_actions.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/renamed_pill.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_writer.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/log_news_box.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_outcome.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/player_checks/data/player_check_repository.dart';
import 'package:gedfa_connect/features/player_checks/domain/player_check.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/team_sheet_view_screen.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/played_marks.dart';
import 'package:gedfa_connect/features/match_reports/data/played_match.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/officials_card.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/kit_thumb.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';

/// Match details (mockups F5 coming up, F6 played): a stadium-night header
/// with both crests, the kick-off and a countdown; then the match info
/// (date, time, ground with directions, competition, match length, team
/// sheets due), what changed, the kits each side wears, team sheets and
/// officials. The FA ([isFa]) can also manage the match from here.
class MatchDetailsScreen extends ConsumerWidget {
  const MatchDetailsScreen({
    super.key,
    required this.fixtureId,
    this.isFa = false,
    this.isOfficial = false,
    this.spot,
  });

  /// HT: the place to scroll to and light up.
  final MatchSpot? spot;

  final String fixtureId;
  final bool isFa;

  /// An appointed official (3.5b, RD3): the officials with Can't make it;
  /// the team sheets open to them at the lock (3.5c).
  final bool isOfficial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixtureAsync = ref.watch(fixtureProvider(fixtureId));
    return fixtureAsync.when(
      loading: () => const Scaffold(body: LoadingView(message: 'Loading the match…')),
      error: (error, _) =>
          Scaffold(body: ErrorView(message: appErrorMessage(error))),
      data: (f) => f == null
          ? const Scaffold(
              body: EmptyView(
                icon: Icons.event_busy_outlined,
                title: 'Match not found',
                message: 'It may have been removed.',
              ),
            )
          : _Details(
              fixture: f,
              isFa: isFa,
              isOfficial: isOfficial,
              spot: spot,
            ),
    );
  }
}

class _Details extends ConsumerStatefulWidget {
  const _Details({
    required this.fixture,
    required this.isFa,
    this.isOfficial = false,
    this.spot,
  });

  final MatchSpot? spot;
  final Fixture fixture;
  final bool isFa;
  final bool isOfficial;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> with RelistenAtLock {
  // The countdown moves on every minute
  late final Timer _clock;

  /// The renamed team whose "Previously" note is open (JSc2), if any
  String? _openTeamId;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 20), (_) {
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
    final f = widget.fixture;
    final now = DateTime.now();
    // MD-fix: the sheets and the check are fetched again just after the lock
    if (widget.isOfficial || widget.isFa) relistenAtLock(f);
    final open = f.renamedSides
        .where((r) => r.$1.id == _openTeamId)
        .firstOrNull;
    final history =
        ref.watch(fixtureHistoryProvider(f.id)).value ?? const [];
    // "Match added" alone is not news
    final changes = [
      for (final c in history)
        if (c.what != 'Match added') c,
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Hero(
              fixture: f,
              now: now,
              isFa: widget.isFa,
              openTeamId: _openTeamId,
              onPillTap: (id) => setState(
                () => _openTeamId = _openTeamId == id ? null : id,
              ),
            ),
            const FlagStripe(height: 4),
            // The pill's note, under the match card (mockup R2)
            if (open != null)
              ResponsiveCenter(
                maxWidth: 720,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                  child: RenamedNote(
                    side: open.$1,
                    previous: open.$2,
                    isHome: f.isHome(open.$1.id),
                    onClose: () => setState(() => _openTeamId = null),
                  ),
                ),
              ),
            ResponsiveCenter(
              maxWidth: 720,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The main referee's report, from kick-off (4a1)
                    if (widget.isOfficial) _MatchReportCard(fixture: f, now: now),
                    // 4c: the FA reviews; the clubs see what happened
                    if (widget.isFa) FaReportCard(fixture: f, now: now),
                    if (!widget.isOfficial)
                      MatchOutcome(fixture: f),
                    // The live log from the bench (4a2)
                    if (widget.isOfficial || widget.isFa)
                      _LiveLogCard(fixture: f, now: now, isFa: widget.isFa),
                    const DashboardSectionTitle(title: 'Match info'),
                    _Info(fixture: f, now: now),
                    if (changes.isNotEmpty) ...[
                      const DashboardSectionTitle(title: 'What changed'),
                      _Changes(changes: changes),
                    ],
                    DashboardSectionTitle(
                      title: f.isPlayed(now) ? 'What they wore' : 'What they wear',
                      trailing: "From each team's kits",
                    ),
                    _Kits(fixture: f),
                    DashboardSectionTitle(
                      title: 'Team sheets',
                      trailing: f.sheetDueAt == null
                          ? null
                          : 'Due ${formatShortDate(f.sheetDueAt!)}, '
                              '${formatTime(f.sheetDueAt!)}',
                    ),
                    Spotlight(
                      on: widget.spot == MatchSpot.sheets,
                      child: widget.isOfficial
                          // Officials see both sheets from the lock (3.5c)
                          ? _OfficialSheets(fixture: f, now: now)
                          : _Sheets(fixture: f, now: now, isFa: widget.isFa),
                    ),
                    // The commissioner's players check (3.6b, MC2)
                    if (widget.isOfficial || widget.isFa)
                      _PlayersCheckCard(
                        fixture: f,
                        now: now,
                        isFa: widget.isFa,
                      ),
                    // What the check found, from the lock (3.6c, MC5)
                    if ((widget.isOfficial || widget.isFa) &&
                        (widget.isFa || f.lockedViewsOpen(now)))
                      _PlayersCheckResults(fixture: f),
                    // The FA appoints; the clubs see them 24 h before (3.5a)
                    OfficialsSection(
                      fixture: f,
                      isFa: widget.isFa,
                      isOfficial: widget.isOfficial,
                      lit: widget.spot == MatchSpot.officials,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- The header ----------

class _Hero extends StatelessWidget {
  const _Hero({
    required this.fixture,
    required this.now,
    required this.isFa,
    required this.openTeamId,
    required this.onPillTap,
  });

  final Fixture fixture;
  final DateTime now;
  final bool isFa;

  /// JSc2: the renamed team whose note is open, and a tap on its pill
  final String? openTeamId;
  final ValueChanged<String> onPillTap;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    // A report may come before two hours have passed (4b)
    final played = f.isPlayed(now) || (f.isScheduled && f.result != null);
    final kickoff = f.kickoffAt;
    final top = MediaQuery.paddingOf(context).top;
    const white = TextStyle(color: Colors.white);
    final soft = Colors.white.withValues(alpha: 0.85);

    // "DIVISION · MATCHDAY 4" or "JUVENILE U15 · MATCHDAY 2"
    final competition = '${f.ageGroup == null ? 'DIVISION' : 'JUVENILE '
        '${f.ageGroup!.label}'} · MATCHDAY ${f.round}';

    // Middle: the time, the score to come, or why there's none
    final Widget middle;
    if (f.isCancelled) {
      middle = const _Middle(big: '✕', small: 'CANCELLED');
    } else if (f.isPostponed || kickoff == null) {
      middle = const _Middle(big: 'TBC', small: 'POSTPONED');
    } else if (played) {
      middle = _Middle(
        big: switch (f.result?.counted) {
          final s? => '${s.home} : ${s.away}',
          null => '– : –',
        },
        small:
            '${f.result?.counted == null
                ? 'PLAYED'
                : f.result!.awarded != null
                ? 'AWARDED'
                : 'FULL TIME'}'
            ' · ${formatShortDate(kickoff).toUpperCase()}',
      );
    } else {
      final t = formatTime(kickoff).split(' ');
      middle = _Middle(
        big: t.first,
        small: '${t.last.toUpperCase()} · '
            '${formatShortDate(kickoff).toUpperCase()}',
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 1.3,
          colors: played || !f.isScheduled
              ? AppColors.matchHeroGrey
              : AppColors.matchHeroBlue,
          stops: const [0, 0.45, 1],
        ),
      ),
      child: Stack(
        children: [
          // Pitch lines and a gold floodlight glow, only for looks
          const Positioned.fill(
            child: Opacity(
              opacity: 0.13,
              child: CustomPaint(painter: _PitchPainter()),
            ),
          ),
          if (!played && f.isScheduled)
            Positioned(
              top: -130,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.ghanaGold.withValues(alpha: 0.35),
                        AppColors.ghanaGold.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(8, top + 8, 8, 22),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      tooltip: 'Back',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Match details',
                        style: white.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (isFa)
                      Consumer(
                        builder: (context, ref, _) => IconButton(
                          onPressed: () =>
                              showFixtureActions(context, ref, f),
                          tooltip: 'Manage this match',
                          style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.14),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.more_horiz),
                        ),
                      ),
                  ],
                ),
                // A renamed team: the gold pill in the top-right corner,
                // under the ⋯ (mockup R2)
                if (f.renamedSides.isEmpty)
                  const SizedBox(height: 12)
                else
                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (side, previous) in f.renamedSides)
                          RenamedPill(
                            side: side,
                            previous: previous,
                            open: openTeamId == side.id,
                            onTap: () => onPillTap(side.id),
                            maxWidth: 240,
                          ),
                      ],
                    ),
                  ),
                Text(
                  competition,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: soft,
                    fontSize: 11.5,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _BigTeam(side: f.home, label: 'HOME')),
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: middle,
                      ),
                      Expanded(child: _BigTeam(side: f.away, label: 'AWAY')),
                    ],
                  ),
                ),
                // Under the score (Isaac): "Report with the FA"…
                if (f.result case final result?
                    when result.labels.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ResultLabels(
                    result: result,
                    colour: Colors.white.withValues(alpha: 0.85),
                  ),
                ],
                if (f.isScheduled && !played && kickoff != null) ...[
                  const SizedBox(height: 16),
                  _Countdown(kickoff: kickoff),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.stadium_outlined, size: 18, color: soft),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        f.venue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: soft, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
                if (played) ...[
                  const SizedBox(height: 4),
                  if (f.result == null)
                    Text(
                      "The score comes with the referee's report",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 11.5,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Middle extends StatelessWidget {
  const _Middle({required this.big, required this.small});

  final String big;
  final String small;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          big,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        Text(
          small,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _BigTeam extends StatelessWidget {
  const _BigTeam({required this.side, required this.label});

  final FixtureSide side;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.85),
              width: 3,
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.deepShadow,
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: FixtureCrest(side: side, size: 72),
        ),
        const SizedBox(height: 8),
        Text(
          side.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.75),
            fontSize: 10.5,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}

/// Days, hours, minutes and seconds to kick-off. It ticks every second by
/// itself, so the rest of the page isn't rebuilt each second.
class _Countdown extends StatefulWidget {
  const _Countdown({required this.kickoff});

  final DateTime kickoff;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.kickoff.difference(DateTime.now());
    final l = left.isNegative ? Duration.zero : left;
    String two(int n) => n.toString().padLeft(2, '0');
    Widget box(String value, String label, {Color color = Colors.white}) =>
        Container(
          constraints: const BoxConstraints(minWidth: 58),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  // Digits keep their width, so the boxes don't jiggle
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 9.5,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        );
    return Semantics(
      // Read out without the seconds, which change too fast to listen to
      label: 'Kick-off in ${l.inDays} days, ${l.inHours % 24} hours, '
          '${l.inMinutes % 60} minutes',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          box('${l.inDays}', 'DAYS'),
          const SizedBox(width: 8),
          box(two(l.inHours % 24), 'HRS'),
          const SizedBox(width: 8),
          box(two(l.inMinutes % 60), 'MIN'),
          const SizedBox(width: 8),
          // Seconds in gold, as on the matchday card (mockup 3.0)
          box(two(l.inSeconds % 60), 'SEC', color: AppColors.ghanaGold),
        ],
      ),
    );
  }
}

/// A football pitch in thin lines (the header background).
class _PitchPainter extends CustomPainter {
  const _PitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final w = size.width, h = size.height;
    final pitch = Rect.fromLTRB(w * 0.06, h * 0.04, w * 0.94, h * 0.96);
    canvas.drawRect(pitch, p);
    canvas.drawLine(Offset(pitch.left, h / 2), Offset(pitch.right, h / 2), p);
    canvas.drawCircle(Offset(w / 2, h / 2), w * 0.13, p);
    final boxW = w * 0.44, boxH = h * 0.14;
    canvas.drawRect(
      Rect.fromLTWH((w - boxW) / 2, pitch.top, boxW, boxH),
      p,
    );
    canvas.drawRect(
      Rect.fromLTWH((w - boxW) / 2, pitch.bottom - boxH, boxW, boxH),
      p,
    );
  }

  @override
  bool shouldRepaint(_PitchPainter oldDelegate) => false;
}

// ---------- The body ----------

class _Info extends StatelessWidget {
  const _Info({required this.fixture, required this.now});

  final Fixture fixture;
  final DateTime now;

  static const _weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    final k = f.kickoffAt;
    final due = f.sheetDueAt;
    final group = f.ageGroup;

    final status = switch (f.status) {
      FixtureStatus.cancelled => 'Cancelled',
      FixtureStatus.postponed => 'Postponed, new date to come',
      FixtureStatus.scheduled when f.isPlayed(now) => 'Played',
      FixtureStatus.scheduled => 'Scheduled',
    };

    return DashboardCard(
      child: Column(
        children: [
          _Line(
            icon: Icons.calendar_today_outlined,
            title: k == null
                ? 'Date to come'
                : '${_weekdays[k.toLocal().weekday - 1]}, '
                    '${formatShortDate(k).substring(4)} ${k.toLocal().year}',
            detail: k == null ? 'The FA sets the new date' : 'Date',
          ),
          if (k != null)
            _Line(
              icon: Icons.schedule_outlined,
              title: formatTime(k),
              detail: 'Kick-off',
            ),
          _Line(
            icon: Icons.location_on_outlined,
            title: f.venue,
            detail: '${f.home.name} is the home team',
            trailing: TextButton.icon(
              onPressed: () => openLink(directionsLink(f.venue)),
              icon: const Icon(Icons.directions_outlined, size: 18),
              label: const Text('Directions'),
            ),
          ),
          _Line(
            icon: Icons.emoji_events_outlined,
            title: '${f.category.label} League'
                '${group == null ? '' : ' ${group.label}'} · Matchday ${f.round}',
            detail: 'Competition',
          ),
          _Line(
            icon: Icons.timer_outlined,
            title: group?.matchLengthText ?? '2 × 45 min',
            detail: group?.playUpText ?? 'Match length',
          ),
          if (due != null && f.isScheduled)
            _Line(
              icon: Icons.assignment_outlined,
              title: '${formatShortDate(due)}, ${formatTime(due)}',
              detail: 'Team sheets due (1 hour before kick-off)',
            ),
          _Line(
            icon: f.isScheduled
                ? Icons.check_circle_outline
                : Icons.error_outline,
            title: status,
            detail: (f.note ?? '').isNotEmpty && !f.isScheduled
                ? 'Reason: ${f.note}'
                : 'Status',
          ),
        ],
      ),
    );
  }
}

class _Changes extends StatelessWidget {
  const _Changes({required this.changes});

  final List<FixtureChange> changes;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      child: Column(
        children: [
          for (final c in changes.take(5))
            _Line(
              icon: Icons.history,
              title: c.what,
              detail: [
                if (c.at != null) formatDayMonthTime(c.at!),
                if ((c.reason ?? '').isNotEmpty) 'Why: ${c.reason}',
              ].join(' · '),
            ),
        ],
      ),
    );
  }
}

class _Kits extends StatelessWidget {
  const _Kits({required this.fixture});

  final Fixture fixture;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    Widget side(FixtureSide team, KitChoice outfield, KitChoice gk) =>
        Expanded(
          child: DashboardCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    KitThumb(
                      kit: outfield.kit,
                      height: 84,
                      semanticLabel: '${team.name} ${outfield.slot.label}',
                    ),
                    const SizedBox(width: 8),
                    KitThumb(
                      kit: gk.kit,
                      height: 52,
                      semanticLabel: '${team.name} ${gk.slot.label}',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  team.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  outfield.slot.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Goalkeeper: ${gk.slot.label.toLowerCase()}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        side(f.home, f.kits.home, f.kits.homeGk),
        const SizedBox(width: 10),
        side(f.away, f.kits.away, f.kits.awayGk),
      ],
    );
  }
}

/// Team sheets (3.1a2): each side's sheet. The team sees its own and gets
/// Make team sheet / Change; the other team's opens at the lock (3.2).
/// The FA sees whether each sheet is saved.
class _Sheets extends ConsumerWidget {
  const _Sheets({required this.fixture, required this.now, required this.isFa});

  static final _compact = FilledButton.styleFrom(
    minimumSize: const Size(0, 40),
    padding: const EdgeInsets.symmetric(horizontal: 14),
  );

  final Fixture fixture;
  final DateTime now;
  final bool isFa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final due = f.sheetDueAt;
    final open = due != null && f.isScheduled && due.isAfter(now);
    final left = due?.difference(now);
    final when = left == null
        ? ''
        : left.inDays >= 1
            ? 'Due in ${left.inDays} d'
            : 'Due in ${left.inHours} h ${left.inMinutes % 60} min';
    final myTeamId = isFa ? null : ref.watch(myTeamProvider).value?.id;

    // The lock passed (or the match is off): the opponent may look (3.2),
    // a minute after it (MD-fix: the phone's clock may be a little fast)
    final locked = due != null && !due.isAfter(now);
    final opponentMaySee = f.lockedViewsOpen(now);

    Widget row(FixtureSide side) {
      final canSee = isFa || side.id == myTeamId || opponentMaySee;
      final read = canSee ? ref.watch(teamSheetProvider((f.id, side.id))) : null;
      // MD-fix: couldn't read it: say so, never "No sheet saved"
      if (read != null && read.hasError && !read.hasValue) {
        return LoadProblemLine(
          leading: FixtureCrest(side: side),
          title: side.name,
          onRetry: () => ref.invalidate(teamSheetProvider((f.id, side.id))),
        );
      }
      final sheet = read?.value;
      final savedAt = sheet?.savedAt;
      final mine = side.id == myTeamId;
      final detail = !canSee
          ? 'You see it when it locks, 1 hour before kick-off'
          : savedAt != null
              ? 'Saved ${formatShortDate(savedAt)}, ${formatTime(savedAt)} · '
                  '${sheet!.playerCount} players'
                  '${mine ? ' · the FA can see it' : ''}'
              : open
                  ? 'Not started'
                  : 'No sheet saved';
      return _Line(
        leading: FixtureCrest(side: side),
        title: mine ? '${side.name} (you)' : side.name,
        detail: detail,
        // Our sheet: View (saved), Make team sheet / Change (until the
        // lock). The theme's buttons are full-width, so these get a small
        // minimum size: in a row a full-width button can't lay out.
        trailing: mine && (open || savedAt != null)
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (savedAt != null)
                    FilledButton.tonal(
                      style: _compact,
                      onPressed: () =>
                          context.open(Routes.teamSheet(f.id, check: true)),
                      child: const Text('View'),
                    ),
                  if (savedAt != null && open) const SizedBox(width: 6),
                  if (open)
                    FilledButton.tonal(
                      style: _compact,
                      onPressed: () => context.open(Routes.teamSheet(f.id)),
                      child: Text(sheet == null ? 'Make team sheet' : 'Change'),
                    ),
                ],
              )
            // The FA any time, the opponent from the lock: View (3.2)
            : savedAt != null
                ? FilledButton.tonal(
                    style: _compact,
                    onPressed: () => context.open(
                      isFa
                          ? Routes.adminMatchSheet(f.id, side.id)
                          : Routes.teamMatchSheet(f.id, side.id),
                    ),
                    child: const Text('View'),
                  )
                : open
                    ? FixtureTag(when, tone: AccentTone.gold)
                    : null,
      );
    }

    final card = DashboardCard(
      child: Column(children: [row(f.home), row(f.away)]),
    );
    // The FA prints the official sheet once a team has saved (3.3); a team
    // prints its own once saved (3.3b)
    final anySaved =
        isFa &&
        [f.home, f.away].any(
          (side) => ref.watch(teamSheetProvider((f.id, side.id))).value != null,
        );
    final myId = f.home.id == myTeamId || f.away.id == myTeamId
        ? myTeamId
        : null;
    final mySaved =
        myId != null &&
        ref.watch(teamSheetProvider((f.id, myId))).value != null;
    if (!anySaved && !mySaved) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card,
        const SizedBox(height: 8),
        if (isFa)
          _OfficialSheetCard(route: Routes.adminMatchPdf(f.id), locked: locked)
        else
          _OfficialSheetCard(
            route: Routes.teamMatchPdf(f.id),
            locked: locked,
            ownTeam: true,
          ),
      ],
    );
  }
}

/// Official team sheet (3.3, MC4): opens the PDF to print or share. For a
/// team ([ownTeam], 3.3b), its own sheet.
class _OfficialSheetCard extends StatelessWidget {
  const _OfficialSheetCard({
    required this.route,
    required this.locked,
    this.ownTeam = false,
  });

  final String route;

  /// Before the lock the paper says DRAFT.
  final bool locked;
  final bool ownTeam;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      onTap: () => context.open(route),
      child: _Line(
        icon: Icons.picture_as_pdf_outlined,
        title: ownTeam ? 'Print your team sheet' : 'Official team sheet',
        detail: ownTeam
            ? locked
                  ? 'Your players with their IDs and kits · print or share'
                  : 'A draft until the lock: you can still change it'
            : locked
            ? 'Both teams with player IDs, kits and officials · print or share'
            : 'A draft until the lock: the teams can still change',
        trailing: FilledButton.tonal(
          style: _Sheets._compact,
          onPressed: () => context.open(route),
          child: const Text('Open PDF'),
        ),
      ),
    );
  }
}

/// The match officials' team sheets (3.5c, MC1). Before the lock, when
/// they open; from the lock, both teams' sheets with each player's ID (the
/// home one open, the away one a tap away).
class _OfficialSheets extends ConsumerStatefulWidget {
  const _OfficialSheets({required this.fixture, required this.now});

  final Fixture fixture;
  final DateTime now;

  @override
  ConsumerState<_OfficialSheets> createState() => _OfficialSheetsState();
}

class _OfficialSheetsState extends ConsumerState<_OfficialSheets> {
  late final _open = <String>{widget.fixture.home.id};

  @override
  Widget build(BuildContext context) {
    final f = widget.fixture;
    // MD-fix: the lock, or kept from before a postpone with no new date;
    // the sheets open a minute after it (the phone's clock may be fast)
    final due = f.lockAt;
    final locked = f.lockedViewsOpen(widget.now);
    if (!locked) {
      return DashboardCard(
        child: _Line(
          icon: Icons.lock_clock_outlined,
          title: 'Both team sheets',
          detail: due == null
              ? 'They open to you 1 hour before kick-off.'
              : 'They open to you at ${formatTime(due)}, 1 hour before '
                    'kick-off, with player IDs.',
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    // Who really played (4c2): P for the starters, the live log, the report
    final played = ref.watch(playedMatchProvider(f.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlayedLine(
          played: played,
          onRetry: () => ref.invalidate(sentReportProvider(f.id)),
        ),
        for (final side in [f.home, f.away]) ...[
          if (side != f.home) const SizedBox(height: 8),
          switch (ref.watch(teamSheetProvider((f.id, side.id)))) {
            // MD-fix: couldn't read it (not "No sheet saved"): Try again
            AsyncValue(hasError: true, hasValue: false) => DashboardCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: LoadProblemLine(
                  leading: FixtureCrest(side: side),
                  title: side.name,
                  onRetry: () => relistenMatch(ref, f),
                ),
              ),
            ),
            AsyncValue(isLoading: true, hasValue: false) => DashboardCard(
              child: _Line(
                leading: FixtureCrest(side: side),
                title: side.name,
                detail: 'Getting the sheet…',
              ),
            ),
            AsyncValue(value: null) => DashboardCard(
              child: _Line(
                leading: FixtureCrest(side: side),
                title: side.name,
                detail: 'No sheet saved',
              ),
            ),
            AsyncValue(value: final sheet?) when _open.contains(side.id) =>
              GestureDetector(
                onTap: () => setState(() => _open.remove(side.id)),
                child: savedSheetPaper(f, sheet, showIds: true, played: played),
              ),
            AsyncValue(value: final sheet?) => DashboardCard(
              onTap: () => setState(() => _open.add(side.id)),
              child: _Line(
                leading: FixtureCrest(side: side),
                title: side.name,
                detail:
                    '${f.isHome(side.id) ? 'Home' : 'Away'} · '
                    '${sheet.playerCount} players · locked',
                trailing: Text(
                  'Open',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          },
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
          child: Text(
            'Locked ${formatTime(due!)}. Tap a sheet to close it.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 10),
        _OfficialSheetCard(route: Routes.refereeMatchPdf(f.id), locked: true),
      ],
    );
  }
}

/// The way into the match report (4a1): only for the main referee, from
/// kick-off, first on the page because it is what is left to do.
class _MatchReportCard extends ConsumerWidget {
  const _MatchReportCard({required this.fixture, required this.now});

  final Fixture fixture;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final me = ref.watch(appUserProvider).value;
    final officials = ref.watch(matchOfficialsProvider(f.id)).value;
    if (me == null ||
        officials?[OfficialPlace.referee]?.uid != me.uid ||
        !canWriteReport(f, now)) {
      return const SizedBox.shrink();
    }
    final draft = ref.watch(reportDraftProvider(f.id)).report;
    final log = ref.watch(liveLogProvider(f.id)).value;
    final savedAt = draft?.savedAt;
    final sent = ref.watch(sentReportProvider(f.id)).value;
    final String detail, button;
    if (draft?.signedAt != null) {
      detail = 'Signed. It goes to GEDFA as soon as there is signal.';
      button = 'See where it is';
    } else if (sent != null && !sent.isReturned) {
      detail = sent.isApproved
          ? 'Approved by the FA. The clubs can see the details.'
          : 'Sent to GEDFA ${formatShortDate(sent.signedAt)} at '
                '${formatTime(sent.signedAt)}. The FA is checking it.';
      button = 'See where it is';
    } else if (sent != null) {
      detail = 'The FA sent it back: "${sent.returnReason}"';
      button = 'Correct the report';
    } else if (savedAt != null) {
      final waiting = log == null ? 0 : newsFromLog(draft!, log).length;
      detail =
          'Draft saved on this device, ${formatShortDate(savedAt)} at '
          '${formatTime(savedAt)}.'
          '${waiting == 0 ? '' : ' $waiting new from the live log.'}';
      button = 'Continue the report';
    } else if (log != null && !log.isEmpty) {
      final missing = log.startReport(f).reasonsMissing;
      detail =
          '${log.isFinished ? 'Already filled from the live log.' : 'The live log so far is in it.'}'
          ' Check it against your notes'
          '${missing == 0 ? '.' : '; ${reasonsMissingText(missing)}'}';
      button = 'Check the report';
    } else {
      detail = f.isPlayed(now)
          ? 'Nobody kept a live log. Fill it in from your notes.'
          : 'Write the goals, cards and substitutions from your notes. '
                'It works with no signal too.';
      button = 'Write the report';
    }
    return _MatchDayTask(
      title: 'Your match report',
      detail: detail,
      button: button,
      onPressed: () => context.open(Routes.refereeMatchReport(f.id)),
    );
  }
}

/// The way into the live log (4a2): only for the 4th official, or the
/// commissioner when there is none, from kick-off.
class _LiveLogCard extends ConsumerWidget {
  const _LiveLogCard({
    required this.fixture,
    required this.now,
    required this.isFa,
  });

  final Fixture fixture;
  final DateTime now;
  final bool isFa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final uid = ref.watch(appUserProvider).value?.uid;
    final officials = ref.watch(matchOfficialsProvider(f.id)).value;
    final fourth = officials?[OfficialPlace.fourth];
    final commissioner =
        uid != null && officials?[OfficialPlace.commissioner]?.uid == uid;
    // The commissioner, with a 4th official appointed: from the lock
    final mayTakeOver =
        commissioner &&
        fourth != null &&
        f.isScheduled &&
        f.result == null &&
        f.lockedViewsOpen(now);

    Future<void> setAbsent(bool absent) async {
      try {
        await ref
            .read(officialsRepositoryProvider)
            .setFourthAbsent(f.id, absent: absent, by: uid!);
      } catch (error) {
        if (context.mounted) {
          AppToast.error(context, appErrorMessage(error));
        }
      }
    }

    if (mayTakeOver && !officials!.isFourthAbsent) {
      return _MatchDayTask(
        title: 'Live log',
        detail: '${fourth.name}, 4th official, keeps it.',
        button: "The 4th official isn't here",
        quiet: true,
        onPressed: () async {
          final sure = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text("The 4th official isn't here?"),
              content: Text(
                'You keep the live log instead of ${fourth.name}. If they '
                'arrive, you can give it back.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('I keep the log'),
                ),
              ],
            ),
          );
          if (sure == true) await setAbsent(true);
        },
      );
    }
    if (mayTakeOver && !canWriteReport(f, now)) {
      return _MatchDayTask(
        title: 'You keep the live log',
        detail:
            "${fourth.name}, 4th official, isn't here. It opens at "
            'kick-off, ${formatTime(f.kickoffAt!)}.',
        button: 'The 4th official has arrived',
        quiet: true,
        onPressed: () => setAbsent(false),
      );
    }
    // Closed once the referee has sent the report (4b)
    if (f.result != null) return const SizedBox.shrink();
    if (!isLiveLogger(officials, uid) || !canWriteReport(f, now)) {
      return const SizedBox.shrink();
    }
    final state = ref.watch(liveLogWriterProvider(f.id));
    final online = ref.watch(isOnlineProvider).value ?? true;
    return _MatchDayTask(
      title: 'You are the ${liveLogPlace(officials) == OfficialPlace.fourth ? '4th official' : 'commissioner'}',
      detail: !online || !state.isSynced
          ? 'No signal. What you log is safe on this phone and syncs by '
                'itself later.'
          : 'Log goals, cards, substitutions and added time from the bench. '
                'The referee checks it after the match.',
      button: 'Open the live log',
      onPressed: () => context.open(
        isFa ? Routes.adminLiveLog(f.id) : Routes.refereeLiveLog(f.id),
      ),
      other: !mayTakeOver
          ? null
          : ('The 4th official has arrived', () => setAbsent(false)),
    );
  }
}

/// Something to do on match day: what, why, and the button.
class _MatchDayTask extends StatelessWidget {
  const _MatchDayTask({
    required this.title,
    required this.detail,
    required this.button,
    required this.onPressed,
    this.quiet = false,
    this.other,
  });

  final String title;
  final String detail;
  final String button;
  final VoidCallback onPressed;

  /// An outlined button: for something that is rarely needed.
  final bool quiet;

  /// A second, smaller way under the button.
  final (String, VoidCallback)? other;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: DashboardCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          if (quiet)
            OutlinedButton(
              onPressed: onPressed,
              child: OneLine(Text(button)),
            )
          else
            FilledButton(onPressed: onPressed, child: OneLine(Text(button))),
          if (other case (final label, final tap)?)
            TextButton(onPressed: tap, child: Text(label)),
        ],
      ),
    ),
  );
}

/// Players check (3.6b, MC1): only for the match's commissioner. Before
/// the lock, when it opens; then how many are checked and Check players;
/// after 2 h past kick-off, closed, to look at.
class _PlayersCheckCard extends ConsumerWidget {
  const _PlayersCheckCard({
    required this.fixture,
    required this.now,
    required this.isFa,
  });

  final Fixture fixture;
  final DateTime now;
  final bool isFa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final me = ref.watch(appUserProvider).value;
    final officials = ref.watch(matchOfficialsProvider(f.id)).value;
    final commissioner = officials?[OfficialPlace.commissioner];
    if (me == null || commissioner == null || commissioner.uid != me.uid) {
      return const SizedBox.shrink();
    }
    final opens = CheckWindow.opensAt(f);
    final started = opens != null && !now.isBefore(opens);
    final open = CheckWindow.isOpen(f, now);
    final checked = started
        ? ref.watch(playerChecksProvider(f.id)).value?.results.length ?? 0
        : 0;
    final route = isFa ? Routes.adminMatchCheck(f.id) : Routes.refereeMatchCheck(f.id);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DashboardCard(
        onTap: started ? () => context.open(route) : null,
        child: _Line(
          icon: Icons.how_to_reg_outlined,
          title: 'Players check · you are the commissioner',
          detail: !started
              ? opens == null
                    ? 'Opens 1 hour before kick-off.'
                    : 'Opens at ${formatTime(opens)}, when the sheets lock.'
              : open
              ? '$checked checked · each face against the registered photo'
              : 'Closed · $checked checked',
          trailing: !started
              ? null
              : FilledButton.tonal(
                  style: _Sheets._compact,
                  onPressed: () => context.open(route),
                  child: Text(open ? 'Check players' : 'View'),
                ),
        ),
      ),
    );
  }
}

/// The players check, team by team (3.6c, MC5): for the FA and the
/// match's officials from the lock. "16 of 16 matched · by Kwesi Arthur,
/// 1:52 pm", or who didn't match, with the commissioner's note.
class _PlayersCheckResults extends ConsumerWidget {
  const _PlayersCheckResults({required this.fixture});

  final Fixture fixture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final checksRead = ref.watch(playerChecksProvider(f.id));
    final checks = checksRead.value;
    // MD-fix: couldn't read the check or a sheet: say so, with Try again
    final failed =
        (checksRead.hasError && !checksRead.hasValue) ||
        [f.home, f.away].any((side) {
          final s = ref.watch(teamSheetProvider((f.id, side.id)));
          return s.hasError && !s.hasValue;
        });
    if (failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DashboardSectionTitle(title: 'Players check'),
          DashboardCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: LoadProblemLine(
                title: 'Players check',
                onRetry: () => relistenMatch(ref, f),
              ),
            ),
          ),
        ],
      );
    }

    Widget row(FixtureSide side) {
      final sheet = ref.watch(teamSheetProvider((f.id, side.id))).value;
      final lines = sheet == null ? const <CheckLine>[] : CheckLine.forSheet(sheet, f);
      final sum = CheckSummary.of(lines, checks);
      final (icon, tone) = sheet == null || sum.checked == 0
          ? (Icons.schedule, AccentTone.grey)
          : sum.mismatches.isNotEmpty
          ? (Icons.report_outlined, AccentTone.red)
          : sum.allMatched
          ? (Icons.how_to_reg_outlined, AccentTone.green)
          : (Icons.how_to_reg_outlined, AccentTone.gold);
      final last = sum.lastAt;
      final by = checks?.byName;
      return _Line(
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: tone.background(isDark),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: tone.foreground(isDark)),
        ),
        title: side.name,
        detail: sheet == null
            ? 'No sheet saved'
            : [
                [
                  sum.counts,
                  if (last != null && by != null)
                    'by $by (commissioner), ${formatTime(last)}',
                ].join(' · '),
                ...sum.mismatchLines,
              ].join('\n'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DashboardSectionTitle(title: 'Players check'),
        DashboardCard(child: Column(children: [row(f.home), row(f.away)])),
      ],
    );
  }
}

/// One row: an icon (or [leading]), a title, a grey line, an optional
/// button or tag on the right.
class _Line extends StatelessWidget {
  const _Line({
    this.icon,
    this.leading,
    required this.title,
    required this.detail,
    this.trailing,
  });

  final IconData? icon;
  final Widget? leading;
  final String title;
  final String detail;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          leading ?? Icon(icon, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          // A button or tag shrinks a little with very large text
          // (at most half the row on a small phone)
          if (trailing case final t?)
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 230),
                child: FittedBox(fit: BoxFit.scaleDown, child: t),
              ),
            ),
        ],
      ),
    );
  }
}
