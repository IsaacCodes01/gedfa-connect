import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/officials/domain/referee_home.dart';

/// Match day, in the header (HT2): both crests and the time left to
/// kick-off, or until the team sheet locks (the team's Home, HT4), on a
/// stadium board. A number flips when it changes.
class MatchDayBoard extends StatelessWidget {
  const MatchDayBoard({
    super.key,
    required this.fixture,
    required this.now,
    this.toLock = false,
  });

  final Fixture fixture;
  final DateTime now;

  /// Counts down to the sheet's lock instead of the kick-off.
  final bool toLock;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    final left = timeLeft(toLock ? f.sheetDueAt! : f.kickoffAt!, now);
    final h = left.hours.toString().padLeft(2, '0');
    final m = left.minutes.toString().padLeft(2, '0');
    final line = toLock
        ? 'until your team sheet locks · ${formatTime(f.sheetDueAt!)}'
        : 'to kick-off · ${formatTime(f.kickoffAt!)} · ${f.venue}';

    Widget side(FixtureSide s) => Expanded(
      child: Column(
        children: [
          FixtureCrest(side: s, size: 44),
          const SizedBox(height: 5),
          Text(
            s.name,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    Widget unit(String text) => Padding(
      padding: const EdgeInsets.only(left: 1, right: 3),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.88),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Semantics(
      container: true,
      label:
          '${f.home.name} versus ${f.away.name}. ${left.hours} hours '
          '${left.minutes} minutes $line',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: 10, right: 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Row(
                    // The crests stay level when one name takes two lines
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      side(f.home),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(top: 9),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FlapDigit(h[0]),
                            const SizedBox(width: 4),
                            FlapDigit(h[1]),
                            const SizedBox(width: 4),
                            unit('h'),
                            FlapDigit(m[0]),
                            const SizedBox(width: 4),
                            FlapDigit(m[1]),
                            const SizedBox(width: 4),
                            unit('min'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      side(f.away),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    line,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One number of the board, on two half cards with a fold in the middle.
class FlapDigit extends StatelessWidget {
  const FlapDigit(this.digit, {super.key});

  final String digit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 42,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        boxShadow: const [
          BoxShadow(color: AppColors.flapShadow, offset: Offset(0, 2)),
        ],
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.5, 0.5, 1],
          colors: [...AppColors.flapTop, ...AppColors.flapBottom],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 500),
            // The old number folds away first, then the new one opens
            switchInCurve: const Interval(0.5, 1),
            switchOutCurve: const Interval(0.5, 1),
            transitionBuilder: (child, flip) => AnimatedBuilder(
              animation: flip,
              child: child,
              builder: (_, child) => Transform.scale(
                scaleY: flip.value.clamp(0.001, 1),
                child: child,
              ),
            ),
            child: Text(
              digit,
              key: ValueKey(digit),
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 27,
                height: 1,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            child: SizedBox(
              height: 1.5,
              child: ColoredBox(color: AppColors.flapShadow),
            ),
          ),
        ],
      ),
    );
  }
}
