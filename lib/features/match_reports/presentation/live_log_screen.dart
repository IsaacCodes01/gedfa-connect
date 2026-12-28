import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_writer.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_sheets.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// The live log (4a2, mockup 4a): the 4th official, or the commissioner
/// when there is none, writes the match down from the bench as it
/// happens. Saved on the phone first, sent when there is signal. The big
/// button walks through the match: half-time (with its added time), the
/// second half, full time.
///
/// A referee alone (4d8) fills it in after each half, or all of it at full
/// time.
class LiveLogScreen extends ConsumerStatefulWidget {
  const LiveLogScreen({
    super.key,
    required this.fixtureId,
    this.isFa = false,
    this.now,
  });

  final String fixtureId;

  /// An FA official who is the commissioner: back to the FA's area.
  final bool isFa;

  /// For tests.
  final DateTime? now;

  @override
  ConsumerState<LiveLogScreen> createState() => _LiveLogScreenState();
}

class _LiveLogScreenState extends ConsumerState<LiveLogScreen> {
  /// The minute on the board moves by itself.
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  String get _fallback => widget.isFa
      ? Routes.adminMatch(widget.fixtureId)
      : Routes.refereeMatch(widget.fixtureId);
  DateTime get _now => widget.now ?? DateTime.now();
  LiveLogWriter get _writer =>
      ref.read(liveLogWriterProvider(widget.fixtureId).notifier);

  @override
  Widget build(BuildContext context) => MatchEditorGate(
    fixtureId: widget.fixtureId,
    title: 'Live log',
    opening: 'Opening the live log…',
    fallback: _fallback,
    now: _now,
    isMine: isLiveLogger,
    notMine: (
      'Only the 4th official',
      'The 4th official keeps the live log, or the commissioner when there '
          'is none, or the referee when there is neither.',
    ),
    builder: _log,
  );

  Widget _log(BuildContext context, Fixture f, MatchOfficials officials) {
    final place = liveLogPlace(officials)!;
    final state = ref.watch(liveLogWriterProvider(f.id));
    final log = state.log;
    final sheets = watchSquads(ref, f, state.squads);
    final appBar = GedfaAppBar(
      title: 'Live log',
      subtitle: '${place.label} · Matchday ${f.round}',
      leading: AppBackButton(fallback: _fallback),
      actions: [
        if (!log.isEmpty || !state.isSynced)
          state.refused
              ? const SavedMark(text: 'Not sent', short: 'Not sent', bad: true)
              : state.isSynced
              ? const SavedMark(text: 'Saved and synced', short: 'Synced')
              : SavedMark.device(context, failed: state.saveFailed),
      ],
    );
    if (sheets.loading) {
      return Scaffold(
        appBar: appBar,
        body: const LoadingView(message: 'Getting both team sheets…'),
      );
    }
    final clock = MatchClock.of(f);
    final report = log.toReport(f, sheets.squads);

    LiveLogWriter writer() =>
        _writer..open(officials[place]!, place, sheets.squads);

    return MatchEditor(
      appBar: appBar,
      match: ReportContext(
        fixture: f,
        report: report,
        clock: clock,
        subsBase:
            (ref.watch(leagueSettingsProvider).value ?? const LeagueSettings())
                .matchdaySubs,
        nowMinute: log.minuteAt(f, clock, _now),
      ),
      board: FlipScoreBoard(
        fixture: f,
        score: report.score(),
        line: log.lineAt(f, clock, _now),
      ),
      periods: log.stage.periodsOver,
      sheetsUnread: sheets.unread,
      top: [
        if (state.refused)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LoadProblemLine(
              title: "The last entries weren't accepted",
              detail:
                  'They are safe on this phone. The FA may have changed the '
                  'officials or the match.',
              onRetry: _writer.retry,
            ),
          ),
      ],
      button: FilledButton(
        onPressed: () => _next(writer(), log, clock, f, place),
        child: OneLine(
          Text(switch (log.stage) {
            LiveStage.first => 'Half-time',
            LiveStage.halfTime => 'Start the second half',
            LiveStage.second => 'Full time',
            LiveStage.finished =>
              place == OfficialPlace.referee
                  ? 'Finished. Check the report'
                  : 'Finished. The referee takes over',
          }),
        ),
      ),
      onPut: (e) => writer().put(e),
      onRemove: (e) => writer().remove(e.id),
      onAddedTime: (period, minutes) =>
          writer().setPeriod(addedTime: {...log.addedTime, period: minutes}),
    );
  }

  Future<void> _next(
    LiveLogWriter writer,
    LiveLog log,
    MatchClock clock,
    Fixture f,
    OfficialPlace place,
  ) async {
    switch (log.stage) {
      case LiveStage.halfTime:
        // Filled in at full time: this is not when the second half began
        final began =
            place != OfficialPlace.referee ||
            _now.isBefore(f.kickoffAt!.add(Duration(minutes: clock.half * 2)));
        writer.setPeriod(
          stage: LiveStage.second,
          secondHalfAt: began ? _now : null,
        );
      case LiveStage.finished:
        place == OfficialPlace.referee
            ? context.open(Routes.refereeMatchReport(f.id))
            : context.goBack(_fallback);
      case LiveStage.first || LiveStage.second:
        final period = log.stage == LiveStage.first ? 0 : 1;
        final minutes = await showAddedTimeSheet(
          context,
          half: clock.periodName(period),
          value: log.addedTime[period],
        );
        if (minutes == null || !mounted) return;
        writer.setPeriod(
          stage: period == 0 ? LiveStage.halfTime : LiveStage.finished,
          addedTime: {...log.addedTime, period: minutes},
        );
    }
  }
}
