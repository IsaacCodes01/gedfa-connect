import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_timeline.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// The FA watches a match (HT6; Isaac, 26 Dec 2026): the 4th official's
/// live log while they play, always with "Live, not final". Once the
/// referee sends the report, it takes the live log's place. Nothing can be
/// changed here.
class FaTimelineScreen extends ConsumerWidget {
  const FaTimelineScreen({super.key, required this.fixtureId});

  final String fixtureId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixture = ref.watch(fixtureProvider(fixtureId));
    final f = fixture.value;
    final Widget body;
    if (f == null) {
      body = fixture.hasError
          ? ErrorView(
              message: appErrorMessage(fixture.error!),
              onRetry: () => ref.invalidate(fixtureProvider(fixtureId)),
            )
          : fixture.isLoading
          ? const LoadingView(message: 'Opening the match…')
          : const EmptyView(
              icon: Icons.event_busy_rounded,
              title: 'No match here',
              message: 'It may have been removed.',
            );
    } else if (f.result != null) {
      body = _Report(fixture: f);
    } else {
      body = _Live(fixture: f);
    }
    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Match timeline',
        subtitle: f == null
            ? null
            : [
                f.category.label,
                ?f.ageGroup?.label,
                if (!f.isCupMatch) 'Matchday ${f.round}' else 'Cup',
              ].join(' · '),
        leading: AppBackButton(fallback: Routes.adminMatch(fixtureId)),
      ),
      body: body,
    );
  }
}

class _Live extends ConsumerWidget {
  const _Live({required this.fixture});

  final Fixture fixture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final read = ref.watch(liveLogProvider(f.id));
    final log = read.value;
    if (log == null) {
      return read.hasError
          ? ErrorView(
              message: appErrorMessage(read.error!),
              onRetry: () => ref.invalidate(liveLogProvider(f.id)),
            )
          : read.isLoading
          ? const LoadingView(message: 'Getting the live log…')
          : const EmptyView(
              icon: Icons.sensors_off_rounded,
              title: 'Nothing logged yet',
              message:
                  'What the 4th official writes while they play shows here '
                  'by itself.',
            );
    }
    final squads = watchSquads(ref, f, const {}).squads;
    final report = log.toReport(f, squads);
    final clock = MatchClock.of(f);
    final line = log.lineAt(f, clock, ref.watch(minuteProvider));
    return _Page(
      board: FlipScoreBoard(
        fixture: f,
        score: report.score(),
        line: '$line · ${f.venue}',
      ),
      banner: _Banner(
        icon: Icons.sensors_rounded,
        tone: AccentTone.red,
        title: 'Live, not final',
        text:
            '${shortName(log.byName)} (${log.place.label}) writes this while '
            "they play. It may have mistakes. The referee's report is the "
            'official one.',
      ),
      timeline: MatchTimeline(
        report: report,
        clock: clock,
        kickoff: 'Kick-off ${formatTime(f.kickoffAt!)}',
        periods: log.stage.periodsOver,
        // Where it stands now is the last line
        closing: log.isFinished || log.stage == LiveStage.halfTime
            ? null
            : line,
        readOnly: true,
        subsBase: 99,
      ),
    );
  }
}

class _Report extends ConsumerWidget {
  const _Report({required this.fixture});

  final Fixture fixture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final read = ref.watch(sentReportProvider(f.id));
    final sent = read.value;
    if (sent == null) {
      return read.isLoading && !read.hasError
          ? const LoadingView(message: "Opening the referee's report…")
          : ErrorView(
              message: read.hasError
                  ? appErrorMessage(read.error!)
                  : "The report isn't here.",
              onRetry: () => ref.invalidate(sentReportProvider(f.id)),
            );
    }
    final MatchReport r = sent.report;
    final clock = MatchClock.of(f, extraTime: r.playedExtraTime);
    final at = sent.sentAt ?? sent.signedAt;
    final sameDay = DateUtils.isSameDay(at.toLocal(), f.kickoffAt!.toLocal());
    return _Page(
      board: FlipScoreBoard(
        fixture: f,
        score: r.score(),
        line:
            '${r.end.finished ? 'Full time' : r.end.ending.label} · '
            '${formatShortDate(f.kickoffAt!)} · ${f.venue}',
      ),
      banner: _Banner(
        icon: Icons.verified_rounded,
        tone: AccentTone.green,
        title: "The referee's report, official",
        text:
            'Sent by ${shortName(sent.refereeName)} '
            '${sameDay ? 'at ${formatTime(at)}' : 'on ${formatShortDate(at)}, ${formatTime(at)}'}. '
            '${sent.isReturned ? 'You sent it back to be corrected.' : 'The live log is closed.'}',
      ),
      timeline: MatchTimeline(
        report: r,
        clock: clock,
        kickoff:
            'Kick-off ${formatTime(r.end.times[ReportTime.kickOff] ?? f.kickoffAt!)}',
        periods: r.halvesBeforeStop(clock) ?? clock.edges.length,
        closing: r.end.finished ? null : r.end.ending.label,
        readOnly: true,
        subsBase: 99,
      ),
      button: sent.status != ReportStatus.submitted
          ? null
          : FilledButton.icon(
              onPressed: () => context.open(Routes.adminReportReview(f.id)),
              icon: const Icon(Icons.fact_check_rounded, size: 20),
              label: const Text('Review the report'),
            ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.board,
    required this.banner,
    required this.timeline,
    this.button,
  });

  final Widget board;
  final Widget banner;
  final Widget timeline;
  final Widget? button;

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      board,
      banner,
      ResponsiveCenter(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            timeline,
            if (button case final b?)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                child: b,
              ),
          ],
        ),
      ),
    ],
  );
}

/// Under the score: what these lines are, live or official.
class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.tone,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final AccentTone tone;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: tone.background(dark),
      child: ResponsiveCenter(
        maxWidth: 720,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: tone.foreground(dark), size: 22),
              const SizedBox(width: 10),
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
                    Text(
                      text,
                      style: const TextStyle(fontSize: 12.5, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
