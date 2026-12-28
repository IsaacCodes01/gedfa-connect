import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_timeline.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/timeline_page.dart';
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
      body = LiveLogView(fixture: f);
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
    return TimelinePage(
      board: FlipScoreBoard(
        fixture: f,
        score: r.score(),
        line:
            '${r.end.finished ? 'Full time' : r.end.ending.label} · '
            '${formatShortDate(f.kickoffAt!)} · ${f.venue}',
      ),
      banner: TimelineBanner(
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
