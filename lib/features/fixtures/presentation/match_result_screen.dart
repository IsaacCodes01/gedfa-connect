import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/pitch_lines_painter.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_outcome.dart';
import 'package:go_router/go_router.dart';

/// A played match's result (MT-g, mockup MT4b "Match result"), opened by
/// tapping a result on Fixtures. A navy scoreboard (crests, the score, the
/// day and the ground); the score as soon as the referee sends the report,
/// the timeline once the FA approves it (Isaac, 25 Dec 2026). Before the
/// report "Result to come" with three steps: Played, Report sent, Approved. Match details
/// stays as it is and opens from the button at the bottom.
class MatchResultScreen extends ConsumerWidget {
  const MatchResultScreen({
    super.key,
    required this.fixtureId,
    this.isFa = false,
  });

  final String fixtureId;
  final bool isFa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixtureAsync = ref.watch(fixtureProvider(fixtureId));
    final f = fixtureAsync.value;
    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Match result',
        subtitle: f == null
            ? null
            : '${f.ageGroup == null ? f.category.label : '${f.category.label} · ${f.ageGroup!.label}'}'
                  ' · Matchday ${f.round}',
        leading: const BackButton(),
      ),
      body: fixtureAsync.when(
        loading: () => const LoadingView(message: 'Loading the result…'),
        error: (error, _) => ErrorView(
          message: appErrorMessage(error),
          onRetry: () => ref.invalidate(fixtureProvider(fixtureId)),
        ),
        data: (f) => f == null
            ? const EmptyView(
                icon: Icons.event_busy_rounded,
                title: 'Match not found',
                message: 'It may have been removed by the FA.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                children: [
                  ResponsiveCenter(
                    maxWidth: 720,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ScoreBoard(fixture: f, score: f.result?.counted),
                        if (f.result == null) ...[
                          const SizedBox(height: 12),
                          ResultToCome(fixture: f),
                        ] else
                          MatchOutcome(fixture: f),
                        if (isFa) FaReportCard(fixture: f, now: DateTime.now()),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            shape: const StadiumBorder(),
                            side: BorderSide(
                              color: Theme.of(context).colorScheme.primary,
                              width: 1.5,
                            ),
                          ),
                          onPressed: () => context.push(
                            isFa
                                ? Routes.adminMatch(f.id)
                                : Routes.teamMatch(f.id),
                          ),
                          icon: const Icon(Icons.info_outline_rounded),
                          label: const Text('Open match details'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// The navy scoreboard: the day and ground on top, the two crests with
/// their names, and in the middle the score ("– –" and PLAYED until the
/// report is approved; FULL-TIME with it).
class ScoreBoard extends StatelessWidget {
  const ScoreBoard({super.key, required this.fixture, this.score});

  final Fixture fixture;
  final MatchScore? score;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    final score = this.score;
    const white = TextStyle(color: Colors.white);
    final soft = white.copyWith(
      fontSize: 11,
      color: Colors.white.withValues(alpha: 0.9),
    );

    Widget side(FixtureSide s) => Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.25),
            ),
            child: FixtureCrest(side: s, size: 48),
          ),
          const SizedBox(height: 6),
          Text(
            s.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: white.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      label:
          '${f.home.name} against ${f.away.name}, '
          '${score == null ? 'played, result to come' : '${score.home} to ${score.away}, full time'}',
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: const [AppColors.navy, AppColors.deepBlue],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: PitchLinesPainter()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        Icon(Icons.event_outlined, size: 14, color: soft.color),
                        Text('${formatShortDate(f.kickoffAt!)} ·', style: soft),
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: soft.color,
                        ),
                        Text(f.venue, style: soft),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        side(f.home),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            children: [
                              Text(
                                score == null
                                    ? '– –'
                                    : '${score.home} – ${score.away}',
                                style: white.copyWith(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.ghanaGold,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  score == null
                                      ? 'PLAYED'
                                      : f.result?.awarded != null
                                      ? 'AWARDED'
                                      : 'FULL-TIME',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        side(f.away),
                      ],
                    ),
                    if (f.result case final result?) ...[
                      const SizedBox(height: 10),
                      ResultLabels(
                        result: result,
                        colour: Colors.white.withValues(alpha: 0.85),
                      ),
                    ],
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

/// "Result to come" (Phase 4 not built yet): the hourglass, a line, and
/// the three steps (1 Played is done; 2 Report sent; 3 Approved).
class ResultToCome extends StatelessWidget {
  const ResultToCome({super.key, required this.fixture});

  final Fixture fixture;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    Widget step(String title, String line, {bool done = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: done
              ? (dark ? AppColors.darkApprovedBg : AppColors.approvedBg)
              : Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: done
                    ? (dark ? AppColors.darkApprovedText : AppColors.greenInk)
                    : scheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              line,
              style: TextStyle(
                fontSize: 10.5,
                color: done
                    ? (dark ? AppColors.darkApprovedText : AppColors.greenInk)
                    : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    return DashboardCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Icon(
            Icons.hourglass_top_rounded,
            size: 34,
            color: dark ? AppColors.darkPendingText : AppColors.goldDark,
          ),
          const SizedBox(height: 8),
          const Text(
            'Result to come',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            "The score appears here when the referee sends the report. The "
            'scorers, assists and cards follow when the FA approves it.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                step(
                  '1 · Played',
                  formatShortDate(fixture.kickoffAt!),
                  done: true,
                ),
                const SizedBox(width: 6),
                step('2 · Report sent', 'by the referee'),
                const SizedBox(width: 6),
                step('3 · Approved', 'by the FA'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
