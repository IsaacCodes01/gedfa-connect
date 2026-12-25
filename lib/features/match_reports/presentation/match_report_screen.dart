import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_sheets.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/log_news_box.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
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
/// How the match ended and the notes come in 4a3, sending in 4b.
class MatchReportScreen extends ConsumerWidget {
  const MatchReportScreen({super.key, required this.fixtureId, this.now});

  final String fixtureId;

  /// For tests.
  final DateTime? now;

  String get _fallback => Routes.refereeMatch(fixtureId);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = this.now ?? DateTime.now();
    return MatchEditorGate(
      fixtureId: fixtureId,
      title: 'Match report',
      opening: 'Opening the match report…',
      fallback: _fallback,
      now: now,
      isMine: (o, uid) => o[OfficialPlace.referee]?.uid == uid,
      notMine: (
        'Only the referee',
        "The match's main referee writes this report.",
      ),
      builder: (context, f, _) => _report(context, ref, f, now),
    );
  }

  Widget _report(BuildContext context, WidgetRef ref, Fixture f, DateTime now) {
    final draft = ref.watch(reportDraftProvider(f.id));
    final saved = draft.report;
    final logRead = ref.watch(liveLogProvider(f.id));
    final log = switch (logRead.value) {
      final l? when !l.isEmpty => l,
      _ => null,
    };
    final sheets = watchSquads(ref, f, saved?.squads ?? const {});
    final appBar = GedfaAppBar(
      title: 'Match report',
      subtitle:
          '${f.ageGroup == null ? f.category.label : '${f.category.label} · ${f.ageGroup!.label}'}'
          ' · Matchday ${f.round}',
      leading: AppBackButton(fallback: _fallback),
      actions: [
        if (saved != null) SavedMark.device(context, failed: draft.saveFailed),
      ],
    );
    if (sheets.loading) {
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
    final clock = MatchClock.of(f);
    final (halfHome, halfAway) = report.score(upTo: clock.half);

    void save(MatchReport r) =>
        ref.read(reportDraftProvider(f.id).notifier).save(r);

    return MatchEditor(
      appBar: appBar,
      match: ReportContext(
        fixture: f,
        report: report,
        clock: clock,
        subsBase:
            (ref.watch(leagueSettingsProvider).value ?? const LeagueSettings())
                .matchdaySubs,
      ),
      board: FlipScoreBoard(
        fixture: f,
        score: report.score(),
        line:
            'Half-time $halfHome–$halfAway · '
            '${formatShortDate(f.kickoffAt!)} · ${f.venue}',
      ),
      periods: _periodsOver(report, clock, f, now),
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
      button: FilledButton(
        onPressed: () => context.goBack(_fallback),
        child: const Text('Done for now'),
      ),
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
