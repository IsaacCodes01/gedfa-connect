import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/commissioner_questions.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_timeline.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sent_steps.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/timeline_page.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// Two pages the commissioner may look at and never change (4d4): the
/// referee's report from the moment it is sent, and the live log when it is
/// closed.
abstract class _ReadOnlyScreen extends ConsumerWidget {
  const _ReadOnlyScreen({
    super.key,
    required this.fixtureId,
    required this.isFa,
    this.now,
  });

  final String fixtureId;

  /// An FA official who is the commissioner: back to the FA's area.
  final bool isFa;

  /// For tests.
  final DateTime? now;

  String get title;

  Widget body(
    BuildContext context,
    WidgetRef ref,
    Fixture f,
    MatchOfficials officials,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fallback = isFa
        ? Routes.adminMatch(fixtureId)
        : Routes.refereeMatch(fixtureId);
    return MatchEditorGate(
      fixtureId: fixtureId,
      title: title,
      opening: 'Opening the match…',
      fallback: fallback,
      now: now ?? ref.watch(minuteProvider),
      isMine: (o, uid) => o[OfficialPlace.commissioner]?.uid == uid,
      notMine: (
        'Only the commissioner',
        "This page is for the match's commissioner.",
      ),
      builder: (context, f, officials) => Scaffold(
        appBar: GedfaAppBar(
          title: title,
          subtitle: 'Read only',
          leading: AppBackButton(fallback: fallback),
        ),
        body: body(context, ref, f, officials),
      ),
    );
  }
}

/// The live log of a match that is over.
class ClosedLogScreen extends _ReadOnlyScreen {
  const ClosedLogScreen({
    super.key,
    required super.fixtureId,
    super.isFa = false,
    super.now,
  });

  @override
  String get title => 'Live log';

  @override
  Widget body(
    BuildContext context,
    WidgetRef ref,
    Fixture f,
    MatchOfficials officials,
  ) => LiveLogView(fixture: f, over: true);
}

/// Mockup 4d, CR4. The incidents and notes the referee wrote are for the FA
/// only, so they aren't here.
class RefereeReportScreen extends _ReadOnlyScreen {
  const RefereeReportScreen({
    super.key,
    required super.fixtureId,
    super.isFa = false,
    super.now,
  });

  @override
  String get title => "The referee's report";

  @override
  Widget body(
    BuildContext context,
    WidgetRef ref,
    Fixture f,
    MatchOfficials officials,
  ) {
    final read = ref.watch(sentReportProvider(f.id));
    if (!read.hasValue) {
      return read.hasError
          ? ErrorView(
              message: appErrorMessage(read.error!),
              onRetry: () => ref.invalidate(sentReportProvider(f.id)),
            )
          : const LoadingView(message: "Opening the referee's report…");
    }
    final sent = read.value;
    if (sent == null) {
      final who = officials[OfficialPlace.referee]?.name;
      final due = SentReport.dueAt(f);
      return EmptyView(
        icon: Icons.description_outlined,
        title: 'Not sent yet',
        message:
            '${who == null
                ? 'No referee is appointed.'
                : ref.watch(minuteProvider).isBefore(due)
                ? '$who has until ${sentWhen(due)}.'
                : 'It was due ${sentWhen(due)}, from $who.'}'
            " You don't need it for your own report.",
      );
    }
    final r = sent.report;
    final clock = MatchClock.of(f, extraTime: r.playedExtraTime);
    final (h, a) = r.score(upTo: clock.half);
    final scheme = Theme.of(context).colorScheme;
    return TimelinePage(
      board: FlipScoreBoard(
        fixture: f,
        score: r.score(),
        line: 'Half-time $h–$a · ${formatShortDate(f.kickoffAt!)} · ${f.venue}',
      ),
      banner: SoftLine(
        icon: Icons.lock_outline_rounded,
        text:
            'You can read it, not change it. ${switch (sent.status) {
              ReportStatus.submitted => 'The FA is checking it.',
              ReportStatus.returned => 'The FA sent it back to the referee to correct.',
              ReportStatus.approved => 'The FA has approved it.',
            }}',
      ),
      timeline: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Text(
              'Signed ${sentWhen(sent.signedAt)} by ${sent.refereeName}.',
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          MatchTimeline(
            report: r,
            clock: clock,
            kickoff:
                'Kick-off ${formatTime(r.end.times[ReportTime.kickOff] ?? f.kickoffAt!)}',
            periods: r.halvesBeforeStop(clock) ?? clock.edges.length,
            closing: r.end.finished ? null : r.end.ending.label,
            readOnly: true,
            subsBase: 99,
          ),
        ],
      ),
    );
  }
}
