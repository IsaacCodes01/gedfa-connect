import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_sheets.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/log_news_box.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/report_steps.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// The referee's match report (4a1, mockup 4a, option A). Every change is
/// saved on the device at once. Only the match's main referee, from
/// kick-off.
///
/// It starts filled from the live log (4a2): until the referee changes
/// something it simply follows the log. From the first change it is
/// theirs, and later entries wait in "New from the live log".
///
/// Then two more pages (4a3): how it ended, and the notes with a last
/// check; a cup match may add extra time and penalties. Sending is 4b.
class MatchReportScreen extends ConsumerStatefulWidget {
  const MatchReportScreen({super.key, required this.fixtureId, this.now});

  final String fixtureId;

  /// For tests.
  final DateTime? now;

  @override
  ConsumerState<MatchReportScreen> createState() => _MatchReportScreenState();
}

enum _Step { timeline, penalties, ending, check }

class _MatchReportScreenState extends ConsumerState<MatchReportScreen> {
  _Step _step = _Step.timeline;

  /// The pages passed on the way here: ← goes back through them.
  final _before = <_Step>[];

  void _go(_Step step) => setState(() {
    _before.add(_step);
    _step = step;
  });
  void _back() => setState(() => _step = _before.removeLast());

  String get _fallback => Routes.refereeMatch(widget.fixtureId);

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now();
    return MatchEditorGate(
      fixtureId: widget.fixtureId,
      title: 'Match report',
      opening: 'Opening the match report…',
      fallback: _fallback,
      now: now,
      isMine: (o, uid) => o[OfficialPlace.referee]?.uid == uid,
      notMine: (
        'Only the referee',
        "The match's main referee writes this report.",
      ),
      builder: (context, f, _) => PopScope(
        canPop: _step == _Step.timeline,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _before.isNotEmpty) _back();
        },
        child: _report(context, f, now),
      ),
    );
  }

  Widget _report(BuildContext context, Fixture f, DateTime now) {
    final draft = ref.watch(reportDraftProvider(f.id));
    final saved = draft.report;
    final logRead = ref.watch(liveLogProvider(f.id));
    final log = switch (logRead.value) {
      final l? when !l.isEmpty => l,
      _ => null,
    };
    final sheets = watchSquads(ref, f, saved?.squads ?? const {});
    final competition =
        '${f.ageGroup == null ? f.category.label : '${f.category.label} · ${f.ageGroup!.label}'}'
        ' · Matchday ${f.round}';
    final appBar = GedfaAppBar(
      title: switch (_step) {
        _Step.timeline => 'Match report',
        _Step.penalties => 'Penalties',
        _Step.ending => 'How it ended',
        _Step.check => 'Notes and check',
      },
      subtitle: switch (_step) {
        _Step.timeline || _Step.penalties => competition,
        _Step.ending => 'Step 2 of 3',
        _Step.check => 'Step 3 of 3',
      },
      leading: _step == _Step.timeline
          ? AppBackButton(fallback: _fallback)
          : BackButton(onPressed: _back),
      actions: [
        if (saved != null)
          SavedMark.device(
            context,
            failed: draft.saveFailed,
            brief: _step != _Step.timeline,
          ),
      ],
    );
    if (sheets.loading && _step == _Step.timeline) {
      return Scaffold(
        appBar: appBar,
        body: const LoadingView(message: 'Getting both team sheets…'),
      );
    }

    final report =
        (saved ??
                log?.startReport(f) ??
                MatchReport(
                  fixtureId: f.id,
                  homeId: f.home.id,
                  awayId: f.away.id,
                ))
            .copyWith(squads: sheets.squads)
            .withLogTimes(log);
    final news = saved == null || log == null
        ? const <LogNews>[]
        : newsFromLog(report, log);
    final clock = MatchClock.of(f, extraTime: report.playedExtraTime);
    final settings =
        ref.watch(leagueSettingsProvider).value ?? const LeagueSettings();
    final (halfHome, halfAway) = report.score(upTo: clock.half);

    void save(MatchReport r) =>
        ref.read(reportDraftProvider(f.id).notifier).save(r);

    void saveEnd(ReportEnd e) => save(report.copyWith(end: e));

    switch (_step) {
      case _Step.timeline:
        break;
      case _Step.ending:
        final problem = report.end.problem(clock);
        return ReportStepPage(
          appBar: appBar,
          button: FilledButton(
            onPressed: problem == null ? () => _go(_Step.check) : null,
            child: OneLine(Text(problem ?? 'Next: notes and check')),
          ),
          children: [
            EndingFields(
              fixture: f,
              end: report.end,
              minPlayers: settings.minPlayers,
              onChanged: saveEnd,
            ),
          ],
        );
      case _Step.penalties:
        final (h, a) = report.score();
        return ReportStepPage(
          appBar: appBar,
          top: FlipScoreBoard(
            fixture: f,
            score: (h, a),
            line:
                'After ${report.playedExtraTime ? 'extra time' : '${clock.last} minutes'} '
                '$h–$a',
          ),
          button: report.shootout.isOver
              ? FilledButton(
                  onPressed: () => _go(_Step.check),
                  child: const OneLine(Text('Next: notes and check')),
                )
              : KickButtons(
                  onKick: (scored) => saveEnd(
                    report.end.copyWith(kicks: [...report.end.kicks, scored]),
                  ),
                ),
          children: [
            PenaltyFields(fixture: f, end: report.end, onChanged: saveEnd),
          ],
        );
      case _Step.check:
        // The planned kick-off and the log's second half, until corrected
        final end = report.end.copyWith(
          times: {
            ReportTime.kickOff: f.kickoffAt!,
            ReportTime.secondHalf: ?log?.secondHalfAt,
            ...report.end.times,
          },
        );
        return ReportStepPage(
          appBar: appBar,
          button: FilledButton(
            onPressed: () {
              saveEnd(end);
              context.goBack(_fallback);
            },
            child: const Text('Save report'),
          ),
          children: [
            CheckFields(
              fixture: f,
              end: end,
              checks: reportChecks(
                report.copyWith(end: end),
                fixture: f,
                clock: clock,
                subsBase: settings.matchdaySubs,
              ),
              onChanged: saveEnd,
            ),
          ],
        );
    }

    final periods =
        report.halvesBeforeStop(clock) ?? _periodsOver(report, clock, f, now);
    final cup = f.isCupMatch;
    final over = periods >= 2 || !report.end.finished;

    Future<void> askAfterNinety() async {
      final next = await showAfterNinetySheet(
        context,
        minutes: clock.half * 2,
        selected: report.end.afterNinety,
      );
      if (next != null) saveEnd(report.end.copyWith(afterNinety: next));
    }

    final (String label, VoidCallback next) = !over
        ? ('Done for now', () => context.goBack(_fallback))
        : report.needsAfterNinety(cup: cup, clock: clock)
        ? ('Next: extra time or penalties', askAfterNinety)
        : report.goesToPenalties(cup: cup, clock: clock)
        ? ('Next: penalties', () => _go(_Step.penalties))
        : ('Next: how it ended', () => _go(_Step.ending));

    return MatchEditor(
      appBar: appBar,
      match: ReportContext(
        fixture: f,
        report: report,
        clock: clock,
        subsBase: settings.matchdaySubs,
      ),
      board: FlipScoreBoard(
        fixture: f,
        score: report.score(),
        line:
            'Half-time $halfHome–$halfAway · '
            '${formatShortDate(f.kickoffAt!)} · ${f.venue}',
      ),
      periods: periods,
      closing: switch (report.end.ending) {
        MatchEnding.fullTime => null,
        MatchEnding.noShow => 'Not played',
        final e =>
          '${e.label}'
              "${report.end.minute == null ? '' : " at ${report.end.minute}'"}",
      },
      // A match that stopped, or never started, before the clock says so
      bottom: !over
          ? TextButton(
              onPressed: () => _go(_Step.ending),
              child: const Text('Stopped, or not played?'),
            )
          : cup && report.end.afterNinety != null
          ? TextButton(
              onPressed: askAfterNinety,
              child: Text('${report.end.afterNinety!.label} · Change'),
            )
          : null,
      sheetsUnread: sheets.unread,
      top: [
        if (logRead.hasError)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LoadProblemLine(
              title: "The live log didn't open",
              onRetry: () => ref.invalidate(liveLogProvider(f.id)),
            ),
          ),
        if (log != null && report.fromLog.isNotEmpty)
          FilledFromLog(log: log, reasonsMissing: report.reasonsMissing),
        if (news.isNotEmpty)
          LogNewsBox(
            fixture: f,
            report: report,
            news: news,
            onAdd: (entries) => save(report.take(entries)),
            onSkip: (entry) => save(report.skip(entry)),
          ),
      ],
      button: FilledButton(onPressed: next, child: OneLine(Text(label))),
      onPut: (e) {
        save(report.withEvent(e));
        return e.id;
      },
      onRemove: (e) => save(report.withoutEvent(e.id)),
      onAddedTime: (period, minutes) => save(
        report.copyWith(addedTime: {...report.addedTime, period: minutes}),
      ),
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
    // The referee said there was extra time: all four halves are over
    if (r.playedExtraTime) return clock.edges.length;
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
}
