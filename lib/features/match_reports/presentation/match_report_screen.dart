import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_writer.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/sheet_photo_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_sheets.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/log_news_box.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/report_paper.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/report_steps.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sent_steps.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sheet_photo_step.dart';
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
/// check; a cup match may add extra time and penalties. The referee reads
/// it on one page and signs the line (4b, option B): sent, it is locked, unless the FA sends
/// it back.
class MatchReportScreen extends ConsumerStatefulWidget {
  const MatchReportScreen({
    super.key,
    required this.fixtureId,
    this.now,
    this.pickPhoto = pickSheetPhoto,
  });

  final String fixtureId;

  /// For tests.
  final Future<Uint8List?> Function(BuildContext) pickPhoto;

  /// For tests.
  final DateTime? now;

  @override
  ConsumerState<MatchReportScreen> createState() => _MatchReportScreenState();
}

enum _Step { timeline, penalties, ending, check, photo, sign }

class _MatchReportScreenState extends ConsumerState<MatchReportScreen> {
  _Step _step = _Step.timeline;

  /// The pages passed on the way here: ← goes back through them.
  final _before = <_Step>[];

  /// When the referee tapped the line; gone when they leave the page.
  DateTime? _signedAt;

  void _go(_Step step) => setState(() {
    _before.add(_step);
    _step = step;
    _signedAt = null;
  });
  void _back() => setState(() {
    _step = _before.removeLast();
    _signedAt = null;
  });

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
      builder: (context, f, officials) => PopScope(
        canPop: _step == _Step.timeline,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _before.isNotEmpty) _back();
        },
        child: _report(context, f, now, officials),
      ),
    );
  }

  Widget _report(
    BuildContext context,
    Fixture f,
    DateTime now,
    MatchOfficials officials,
  ) {
    final me = officials[OfficialPlace.referee]!;
    final myName = me.name;
    final draft = ref.watch(reportDraftProvider(f.id));
    final sentRead = ref.watch(sentReportProvider(f.id));
    final sent = sentRead.value;
    final signedHere = draft.report?.signedAt;
    // Signed: on its way, or with GEDFA. Locked (Isaac, 25 Dec 2026).
    if (signedHere != null || (sent != null && !sent.isReturned)) {
      return _sent(
        f,
        draft.report,
        signedHere == null ? sent : null,
        officials,
        now,
      );
    }
    if (!sentRead.hasValue) {
      return Scaffold(
        appBar: GedfaAppBar(
          title: 'Match report',
          leading: AppBackButton(fallback: _fallback),
        ),
        body: sentRead.hasError
            ? ErrorView(
                message: appErrorMessage(sentRead.error!),
                onRetry: () => ref.invalidate(sentReportProvider(f.id)),
              )
            : const LoadingView(message: 'Opening the match report…'),
      );
    }
    // Sent back: from what GEDFA has (with the FA's corrections), unless
    // the referee has already worked on it again
    final notes = sent == null
        ? null
        : ref.watch(reportNotesProvider(f.id)).value;
    final saved =
        sent == null ||
            (draft.report?.savedAt?.isAfter(sent.returnedAt ?? now) ?? false)
        ? draft.report
        : withNotes(sent.report, notes);
    final logRead = ref.watch(liveLogProvider(f.id));
    // A report sent back is the referee's own: the log has had its say
    // One's own (a referee alone, 4d8): with what still waits on this phone
    final written = isLiveLogger(officials, me.uid)
        ? ref.watch(liveLogWriterProvider(f.id)).log
        : logRead.value;
    final log = switch (written) {
      final l? when !l.isEmpty && sent == null => l,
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
        _Step.photo => 'Sheet photo',
        _Step.sign => 'Sign and send',
      },
      subtitle: switch (_step) {
        _Step.timeline || _Step.penalties => competition,
        _Step.ending => 'Step 2 of 3',
        _Step.check => 'Step 3 of 3',
        _Step.photo => 'Before you sign',
        _Step.sign => 'Read it, then sign',
      },
      leading: _step == _Step.timeline
          ? AppBackButton(fallback: _fallback)
          : BackButton(onPressed: _back),
      actions: [
        if (draft.report != null)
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
          key: ValueKey(_step), // each page starts at its top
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
          key: ValueKey(_step), // each page starts at its top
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
      case _Step.photo:
        final photo = ref.watch(sheetPhotoDraftProvider(f.id));
        final url = report.end.sheetPhotoUrl;
        final has = photo != null || url != null;
        return ReportStepPage(
          key: ValueKey(_step),
          appBar: appBar,
          button: FilledButton(
            onPressed: has ? () => _go(_Step.sign) : null,
            child: OneLine(Text(has ? 'Next: sign' : 'Add the photo first')),
          ),
          children: [
            SheetPhotoFields(
              photo: photo,
              url: url,
              pick: widget.pickPhoto,
              onPicked: (bytes) async {
                // A new photo takes the place of one already uploaded
                if (url != null) saveEnd(report.end.withSheetPhoto(null));
                return ref
                    .read(sheetPhotoDraftProvider(f.id).notifier)
                    .save(bytes);
              },
            ),
          ],
        );
      case _Step.check || _Step.sign:
        // The planned kick-off and the log's second half, until corrected
        final end = report.end.copyWith(
          times: {
            ReportTime.kickOff: f.kickoffAt!,
            ReportTime.secondHalf: ?log?.secondHalfAt,
            ...report.end.times,
          },
        );
        final whole = report.copyWith(end: end);
        final checks = reportChecks(
          whole,
          fixture: f,
          clock: clock,
          subsBase: settings.matchdaySubs,
        );
        final todo = checks.where((c) => !c.ok).length;
        if (_step == _Step.sign) {
          final signedAt = _signedAt;
          return ReportStepPage(
            key: ValueKey(_step), // each page starts at its top
            appBar: appBar,
            button: FilledButton(
              onPressed: signedAt == null || todo > 0
                  ? null
                  : () => _send(f, whole, myName, signedAt),
              child: OneLine(
                Text(
                  signedAt == null
                      ? 'Sign at the bottom first'
                      : 'Send to GEDFA',
                ),
              ),
            ),
            aside: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Text(
                  'Check',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              CheckLines(checks: checks),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Text(switch (SentReport.dueAt(
                  f,
                  finalWhistle: end.times[ReportTime.finalWhistle],
                )) {
                  final due when now.isBefore(due) =>
                    'Due ${formatShortDate(due)}, ${formatTime(due)}.',
                  final due =>
                    'It was due ${formatShortDate(due)}, ${formatTime(due)}. '
                        'You can still send it.',
                }, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
            children: [
              ReportPaper(
                fixture: f,
                report: whole,
                name: myName,
                signedAt: signedAt,
                onSign: () =>
                    setState(() => _signedAt = widget.now ?? DateTime.now()),
              ),
              const SigningNote(),
            ],
          );
        }
        return ReportStepPage(
          key: ValueKey(_step), // each page starts at its top
          appBar: appBar,
          button: FilledButton(
            onPressed: todo > 0
                ? null
                : () {
                    saveEnd(end); // the times that were filled in
                    // 4b3: the chairman may ask for the signed paper too
                    _go(
                      settings.sheetPhotoOn.contains(f.category)
                          ? _Step.photo
                          : _Step.sign,
                    );
                  },
            child: OneLine(
              Text(switch (todo) {
                0 => 'Sign and send',
                1 => '1 thing is missing',
                _ => '$todo things are missing',
              }),
            ),
          ),
          children: [
            CheckFields(
              fixture: f,
              end: end,
              checks: checks,
              onChanged: saveEnd,
              onFix: () => setState(() {
                _before.clear();
                _step = _Step.timeline;
              }),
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
        if (sent?.returnReason case final why?) SentBackBanner(reason: why),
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

  // ---------- Signing (4b) ----------

  Future<void> _send(
    Fixture f,
    MatchReport report,
    String name,
    DateTime signedAt,
  ) async {
    await ref
        .read(reportDraftProvider(f.id).notifier)
        .save(report.signed(signedAt, name));
    if (!mounted) return;
    setState(() {
      _before.clear();
      _step = _Step.timeline;
      _signedAt = null;
    });
    await ref.read(reportSenderProvider(f.id).notifier).send();
  }

  Widget _sent(
    Fixture f,
    MatchReport? draft,
    SentReport? sent,
    MatchOfficials officials,
    DateTime now,
  ) {
    // Listening sends it (again), and clears the draft when GEDFA has it
    final refused = ref.watch(reportSenderProvider(f.id));
    final report = sent?.report ?? draft!;
    final notes = sent == null
        ? null
        : ref.watch(reportNotesProvider(f.id)).value;
    final (home, away) = report.score();
    final due = SentReport.dueAt(
      f,
      finalWhistle: report.end.times[ReportTime.finalWhistle],
    );
    final next = !refused && _owesCommissioners(f, officials, now);
    return ReportStepPage(
      key: const ValueKey('sent'),
      appBar: GedfaAppBar(
        title: 'Match report',
        subtitle: '${f.competitionLabel} · Matchday ${f.round}',
        leading: AppBackButton(fallback: _fallback),
        actions: [
          SavedMark(
            text: refused
                ? 'Not sent'
                : sent == null
                ? 'Waiting'
                : 'Sent',
            short: sent == null ? 'Waiting' : 'Sent',
            bad: refused,
          ),
        ],
      ),
      top: FlipScoreBoard(
        fixture: f,
        score: (home, away),
        line: '${formatShortDate(f.kickoffAt!)} · ${f.venue}',
      ),
      button: refused
          ? Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        ref.read(reportSenderProvider(f.id).notifier).unlock(),
                    child: const OneLine(Text('Open it')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () =>
                        ref.read(reportSenderProvider(f.id).notifier).send(),
                    child: const OneLine(Text('Try again')),
                  ),
                ),
              ],
            )
          : FilledButton(
              style: next ? softButtonStyle(context) : null,
              onPressed: () => context.goBack(_fallback),
              child: const Text('Back to the match'),
            ),
      children: [
        SentSteps(
          fixture: f,
          signedAt: sent?.signedAt ?? draft!.signedAt!,
          sent: sent,
          refused: refused,
          dueAt: due,
        ),
        if (next) _AlsoCommissioners(fixture: f, due: due),
        const SizedBox(height: 8),
        ReportPaper(
          fixture: f,
          report: draft ?? withNotes(report, notes),
          name: sent?.refereeName ?? draft?.signedBy ?? '',
          signedAt: sent?.signedAt ?? draft?.signedAt,
        ),
      ],
    );
  }

  /// No commissioner: the referee sends that report too, where the
  /// chairman's switch was on (4d8). Not known = not said.
  bool _owesCommissioners(Fixture f, MatchOfficials officials, DateTime now) {
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final settings = ref.watch(leagueSettingsProvider).value;
    if (!officials.isRefereeAlone(uid) ||
        !(settings?.asksCommissionerReport(f.category, f.kickoffAt!) ??
            false)) {
      return false;
    }
    final there = ref.watch(sentCommissionerReportProvider(f.id));
    return there.hasValue &&
        there.value == null &&
        ref.watch(commissionerDraftProvider(f.id)).report?.signedAt == null;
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

/// Under "Sent to GEDFA" (mockup 4d, CR4): a referee alone has one more
/// report to write.
class _AlsoCommissioners extends StatelessWidget {
  const _AlsoCommissioners({required this.fixture, required this.due});

  final Fixture fixture;
  final DateTime due;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: DashboardCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'This match had no commissioner',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            "So you send the commissioner's report too: "
            '${ReportSection.counted.length} short sections. Send it by '
            '${sentWhen(due)}.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () =>
                context.open(Routes.refereeCommissionerReport(fixture.id)),
            child: const OneLine(Text("Write the commissioner's report")),
          ),
        ],
      ),
    ),
  );
}
