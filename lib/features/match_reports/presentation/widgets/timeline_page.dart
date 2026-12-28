import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_timeline.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// The live log, only to look at: the FA while they play (HT6), and the
/// commissioner when it is finished (4d4).
class LiveLogView extends ConsumerWidget {
  const LiveLogView({super.key, required this.fixture, this.over = false});

  final Fixture fixture;

  /// The match is over: nothing more comes.
  final bool over;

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
          : EmptyView(
              icon: Icons.sensors_off_rounded,
              title: over ? 'Nothing was logged' : 'Nothing logged yet',
              message: over
                  ? 'Nobody wrote in the live log of this match.'
                  : 'What the 4th official writes while they play shows here '
                        'by itself.',
            );
    }
    final squads = watchSquads(ref, f, const {}).squads;
    final report = log.toReport(f, squads);
    final clock = MatchClock.of(f);
    final line = log.lineAt(f, clock, ref.watch(minuteProvider));
    return TimelinePage(
      board: FlipScoreBoard(
        fixture: f,
        score: report.score(),
        line: '${over ? 'Live log' : line} · ${f.venue}',
      ),
      banner: over
          ? TimelineBanner(
              icon: Icons.lock_outline_rounded,
              tone: AccentTone.grey,
              title: 'Closed',
              text:
                  '${shortName(log.byName)} (${log.place.label}) kept it. You '
                  "can read it, not change it. The referee's report is the "
                  'official one.',
            )
          : TimelineBanner(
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
        periods: over ? 2 : log.stage.periodsOver,
        // Where it stands now is the last line
        closing: over || log.isFinished || log.stage == LiveStage.halfTime
            ? null
            : line,
        readOnly: true,
        subsBase: 99,
      ),
    );
  }
}

/// A match to look at: the score, what this is, and what happened.
class TimelinePage extends StatelessWidget {
  const TimelinePage({
    super.key,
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
class TimelineBanner extends StatelessWidget {
  const TimelineBanner({
    super.key,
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
