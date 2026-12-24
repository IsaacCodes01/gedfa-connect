import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_sheets.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_timeline.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/player_grid.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// The referee's match report (4a1, mockup 4a, option A): the scoreboard,
/// the timeline, and Goal / Card / Sub under the thumb. Every change is
/// saved on the device at once. Only the match's main referee, from
/// kick-off. On a laptop the two teams stand beside the timeline.
///
/// How the match ended and the notes come in 4a3, sending in 4b.
class MatchReportScreen extends ConsumerStatefulWidget {
  const MatchReportScreen({super.key, required this.fixtureId, this.now});

  final String fixtureId;

  /// For tests.
  final DateTime? now;

  @override
  ConsumerState<MatchReportScreen> createState() => _MatchReportScreenState();
}

class _MatchReportScreenState extends ConsumerState<MatchReportScreen> {
  /// The event just added slides into the timeline, and is scrolled to.
  int? _newId;

  /// Laptop: the team shown on the right.
  String? _teamId;

  String get _fallback => Routes.refereeMatch(widget.fixtureId);

  @override
  Widget build(BuildContext context) {
    final fixture = ref.watch(fixtureProvider(widget.fixtureId));
    final officials = ref.watch(matchOfficialsProvider(widget.fixtureId));
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final now = widget.now ?? DateTime.now();

    Widget page(Widget body) => Scaffold(
      appBar: GedfaAppBar(
        title: 'Match report',
        leading: AppBackButton(fallback: _fallback),
      ),
      body: body,
    );

    if (fixture.hasError || officials.hasError) {
      return page(
        ErrorView(
          message: appErrorMessage(fixture.error ?? officials.error!),
          onRetry: () => ref
            ..invalidate(fixtureProvider(widget.fixtureId))
            ..invalidate(matchOfficialsProvider(widget.fixtureId)),
        ),
      );
    }
    if (!fixture.hasValue || !officials.hasValue) {
      return page(const LoadingView(message: 'Opening the match report…'));
    }
    final f = fixture.value;
    if (f == null) {
      return page(
        const EmptyView(
          icon: Icons.event_busy_outlined,
          title: 'Match not found',
          message: 'It may have been removed.',
        ),
      );
    }
    if (uid == null || officials.value?[OfficialPlace.referee]?.uid != uid) {
      return page(
        const EmptyView(
          icon: Icons.lock_outline_rounded,
          title: 'Only the referee',
          message: "The match's main referee writes this report.",
        ),
      );
    }
    if (!canWriteReport(f, now)) {
      return page(
        EmptyView(
          icon: Icons.schedule_rounded,
          title: f.isScheduled ? 'Not yet' : 'Match not played',
          message: f.isScheduled && f.kickoffAt != null
              ? 'You can write the report from kick-off, '
                    '${formatShortDate(f.kickoffAt!)} at '
                    '${formatTime(f.kickoffAt!)}.'
              : 'This match was postponed or cancelled.',
        ),
      );
    }
    return _report(context, f, now);
  }

  Widget _report(BuildContext context, Fixture f, DateTime now) {
    final draft = ref.watch(reportDraftProvider(f.id));
    final saved = draft.report;
    final sheets = {
      for (final id in [f.home.id, f.away.id])
        id: ref.watch(teamSheetProvider((f.id, id))),
    };
    // The names: from the sheets, or the copy kept in the draft (offline)
    final squads = {
      for (final MapEntry(key: id, value: sheet) in sheets.entries)
        id: switch (sheet.value) {
          final s? when s.playerCount > 0 => ReportSquad.fromSheet(s),
          _ => saved?.squad(id) ?? const ReportSquad(),
        },
    };
    bool lacking(String id) => squads[id]!.isEmpty;
    final appBar = GedfaAppBar(
      title: 'Match report',
      subtitle:
          '${f.ageGroup == null ? f.category.label : '${f.category.label} · ${f.ageGroup!.label}'}'
          ' · Matchday ${f.round}',
      leading: AppBackButton(fallback: _fallback),
      actions: [if (saved != null) _SavedMark(failed: draft.saveFailed)],
    );
    if (sheets.entries.any(
      (s) => lacking(s.key) && s.value.isLoading && !s.value.hasError,
    )) {
      return Scaffold(
        appBar: appBar,
        body: const LoadingView(message: 'Getting both team sheets…'),
      );
    }
    final unread = sheets.entries.any(
      (s) => lacking(s.key) && s.value.hasError,
    );

    final report =
        (saved ??
                MatchReport(
                  fixtureId: f.id,
                  homeId: f.home.id,
                  awayId: f.away.id,
                ))
            .copyWith(squads: squads);
    final match = ReportContext(
      fixture: f,
      report: report,
      clock: MatchClock.of(f),
      subsBase:
          (ref.watch(leagueSettingsProvider).value ?? const LeagueSettings())
              .matchdaySubs,
    );
    final (halfHome, halfAway) = report.score(upTo: match.clock.half);
    final board = FlipScoreBoard(
      fixture: f,
      score: report.score(),
      line:
          'Half-time $halfHome–$halfAway · '
          '${formatShortDate(f.kickoffAt!)} · ${f.venue}',
    );
    final timeline = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unread)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LoadProblemLine(
              title: "The team sheets didn't open",
              onRetry: () => relistenMatch(ref, f),
            ),
          ),
        MatchTimeline(
          report: report,
          clock: match.clock,
          kickoff: 'Kick-off ${formatTime(f.kickoffAt!)}',
          periods: _periodsOver(report, match.clock, f, now),
          subsBase: match.subsBase,
          newId: _newId,
          onEvent: (e) => _openEvent(match, e),
          onAddedTime: (p) => _addedTime(match, p),
        ),
      ],
    );

    if (screenSizeOf(context) == ScreenSize.expanded) {
      return Scaffold(appBar: appBar, body: _wide(match, board, timeline));
    }
    return Scaffold(
      appBar: appBar,
      body: Column(
        children: [
          board,
          Expanded(
            child: SingleChildScrollView(
              child: ResponsiveCenter(maxWidth: 620, child: timeline),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (final (type, glyph, label) in const [
                  (MatchEventType.goal, MatchGlyph.goal, 'Goal'),
                  (MatchEventType.card, MatchGlyph.yellow, 'Card'),
                  (MatchEventType.sub, MatchGlyph.sub, 'Sub'),
                ])
                  Expanded(
                    child: _AddButton(
                      glyph: glyph,
                      label: label,
                      onTap: () => _add(match, type),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _doneButton(),
          ],
        ),
      ),
    );
  }

  Widget _doneButton() => FilledButton(
    onPressed: () => context.goBack(_fallback),
    child: const Text('Done for now'),
  );

  Widget _wide(ReportContext match, Widget board, Widget timeline) {
    final f = match.fixture;
    final team = _teamId ?? f.home.id;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            children: [
              board,
              Expanded(
                child: SingleChildScrollView(
                  child: ResponsiveCenter(maxWidth: 620, child: timeline),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 400,
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              children: [
                TeamSwitch(
                  fixture: f,
                  teamId: team,
                  onChanged: (id) => setState(() => _teamId = id),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: PlayerGrid(
                      fixture: f,
                      report: match.report,
                      teamId: team,
                      showOfficials: true,
                      onPick: (id) => _addFor(match, team, id),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: _doneButton(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// How many halves are over: their closing line, with the added time.
  /// By the clock, or because something was written in the next half.
  static int _periodsOver(
    MatchReport r,
    MatchClock clock,
    Fixture f,
    DateTime now,
  ) {
    final since = now.difference(f.kickoffAt!).inMinutes;
    var over = since >= clock.half * 2 + 15
        ? 2
        : since >= clock.half
        ? 1
        : 0;
    for (final e in r.events) {
      final p = clock.periodOf(e.minute);
      if (p > over) over = p;
    }
    for (final p in r.addedTime.keys) {
      if (p + 1 > over) over = p + 1;
    }
    return over.clamp(0, clock.edges.length);
  }

  // ---------- Writing ----------

  void _save(MatchReport report, {int? newId}) {
    setState(() => _newId = newId);
    ref.read(reportDraftProvider(widget.fixtureId).notifier).save(report);
  }

  Future<void> _add(
    ReportContext match,
    MatchEventType type, {
    String? teamId,
    String? personId,
    CardColour card = CardColour.yellow,
  }) async {
    final e = await showAddEventSheet(
      context,
      match,
      type: type,
      teamId: teamId,
      personId: personId,
      card: card,
    );
    if (e != null && mounted) {
      _save(match.report.withEvent(e), newId: e.id);
    }
  }

  Future<void> _addFor(ReportContext match, String team, String person) async {
    final what = await showWhatHappenedSheet(
      context,
      match,
      teamId: team,
      personId: person,
    );
    if (what == null || !mounted) return;
    await _add(match, what.$1, teamId: team, personId: person, card: what.$2);
  }

  Future<void> _openEvent(ReportContext match, MatchEvent e) async {
    // A card with no reason: straight to what is missing
    final choice = match.report.needsReason(e)
        ? EventChoice.correct
        : await showEventSheet(context, match, e);
    if (choice == null || !mounted) return;
    switch (choice) {
      case EventChoice.remove:
        _save(match.report.withoutEvent(e.id));
      case EventChoice.correct:
        final changed = await showCorrectEventSheet(context, match, e);
        if (changed != null && mounted) {
          _save(match.report.withEvent(changed), newId: e.id);
        }
      case EventChoice.assist:
        final id = await showAssistSheet(context, match, e);
        if (id != null && mounted) {
          _save(
            match.report.withEvent(e.withAssist(id.isEmpty ? null : id)),
            newId: e.id,
          );
        }
    }
  }

  Future<void> _addedTime(ReportContext match, int period) async {
    final r = match.report;
    final minutes = await showAddedTimeSheet(
      context,
      half: match.clock.periodName(period),
      value: r.addedTime[period],
    );
    if (minutes != null && mounted) {
      _save(r.copyWith(addedTime: {...r.addedTime, period: minutes}));
    }
  }
}

/// "● Saved on this phone", or in red that it isn't.
class _SavedMark extends StatelessWidget {
  const _SavedMark({required this.failed});

  final bool failed;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final text = failed
        ? 'Not saved'
        : width < 360
        ? 'Saved'
        : width < 600
        ? 'Saved on this phone'
        : 'Saved on this device';
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.circle,
            size: 8,
            color: failed ? AppColors.redGlow : AppColors.darkGreen,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: failed ? AppColors.redGlow : AppColors.navPill,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  final MatchGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      minimumSize: const Size(0, 52),
      foregroundColor: Theme.of(context).colorScheme.onSurface,
    ),
    child: OneLine(
      Row(
        children: [
          MatchIcon(glyph, size: 24),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}
