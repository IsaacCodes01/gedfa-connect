import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';

/// Sign and send (4b, option A): a short summary, the referee's word, and a
/// button to **hold**, so a report is never sent by a slip. True = signed.
Future<bool?> showSignSheet(
  BuildContext context, {
  required Fixture fixture,
  required MatchReport report,
  required String name,
  required DateTime now,
}) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) {
    final scheme = Theme.of(context).colorScheme;
    final soft = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    Widget count(int n, String one, String many) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Text(
              '$n',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            OneLine(Text(n == 1 ? one : many, style: soft)),
          ],
        ),
      ),
    );
    int of(MatchEventType t) => report.events.where((e) => e.type == t).length;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sign and send',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${fixture.home.name} ${scoreText(playedScore(report))} '
                      '${fixture.away.name}',
                      style: soft,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: scheme.outline),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                count(of(MatchEventType.goal), 'goal', 'goals'),
                count(of(MatchEventType.card), 'card', 'cards'),
                count(of(MatchEventType.sub), 'substitution', 'substitutions'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            "This is my true report of the match. After I send it, I can't "
            'change it unless the FA sends it back.',
            style: TextStyle(fontSize: 13.5, height: 1.5),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          Text(
            'Referee · ${formatShortDate(now)}, ${formatTime(now)}',
            style: soft,
          ),
          const SizedBox(height: 12),
          HoldButton(
            label: 'Hold to sign and send',
            onHeld: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
  },
);

/// Fills with green while it is held; let go early and nothing happens.
/// With a screen reader, a double tap does it.
class HoldButton extends StatefulWidget {
  const HoldButton({super.key, required this.label, required this.onHeld});

  final String label;
  final VoidCallback onHeld;

  static const time = Duration(milliseconds: 1300);

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fill;

  @override
  void initState() {
    super.initState();
    _fill =
        AnimationController(
          vsync: this,
          duration: HoldButton.time,
          reverseDuration: const Duration(milliseconds: 150),
          // Holding is the point, not a decoration: also with less motion
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onHeld();
        });
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  void _letGo() {
    if (!_fill.isCompleted) _fill.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onHeld,
      child: Listener(
        onPointerDown: (_) => _fill.forward(),
        onPointerUp: (_) => _letGo(),
        onPointerCancel: (_) => _letGo(),
        child: AnimatedBuilder(
          animation: _fill,
          builder: (context, _) => Container(
            height: 52,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Stack(
              children: [
                FractionallySizedBox(
                  widthFactor: _fill.value,
                  heightFactor: 1,
                  child: const ColoredBox(color: AppColors.ghanaGreen),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: OneLine(
                      Text(
                        widget.label,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _fill.value > 0.5
                              ? Colors.white
                              : scheme.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// After signing: on its way, with GEDFA, approved (mockup SR2).
class SentSteps extends StatelessWidget {
  const SentSteps({
    super.key,
    required this.fixture,
    required this.signedAt,
    this.sent,
    this.refused = false,
    this.dueAt,
  });

  final Fixture fixture;
  final DateTime signedAt;

  /// Null while it is still on this phone.
  final SentReport? sent;
  final bool refused;
  final DateTime? dueAt;

  static String _when(DateTime d) => '${formatShortDate(d)}, ${formatTime(d)}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sent = this.sent;
    final there = sent != null;
    final due = dueAt;
    final (IconData icon, Color colour, String title, String line) = refused
        ? (
            Icons.priority_high_rounded,
            AppColors.cardRed,
            "GEDFA didn't take it",
            'It is safe on this phone. The FA may have changed the match or '
                'its referee. Try again, or open it to correct it.',
          )
        : !there
        ? (
            Icons.schedule_rounded,
            AppColors.goldInk,
            'Signed. Waiting for signal',
            'It goes by itself as soon as this phone is online. You can close '
                'the app.',
          )
        : sent.isApproved
        ? (
            Icons.verified_rounded,
            AppColors.ghanaGreen,
            'Approved by the FA',
            'The clubs can see the details now.',
          )
        : (
            Icons.check_rounded,
            AppColors.ghanaGreen,
            'Sent to GEDFA',
            'Everyone can see the score. You can look at the report, but not '
                'change it.',
          );
    final late_ = due != null && signedAt.isAfter(due);
    final steps = [
      (true, 'Signed by you', _when(signedAt)),
      (
        there,
        there ? 'With GEDFA' : 'On its way',
        there
            ? _when(sent.sentAt ?? sent.signedAt)
            : due == null
            ? ''
            : late_
            ? 'It was due ${_when(due)}'
            : 'It counts as in time: you signed before ${_when(due)}',
      ),
      (
        sent?.isApproved ?? false,
        (sent?.isApproved ?? false) ? 'Approved by the FA' : 'The FA checks it',
        sent?.approvedAt != null
            ? _when(sent!.approvedAt!)
            : 'Approved, or sent back to you with a reason',
      ),
    ];
    return Column(
      children: [
        const SizedBox(height: 24),
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
          child: Icon(icon, size: 48, color: Colors.white),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                line,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        for (final (i, (done, what, detail)) in steps.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(width: 24),
                Column(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.only(top: 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? AppColors.ghanaGreen : null,
                        border: Border.all(
                          width: 2,
                          color: done
                              ? AppColors.ghanaGreen
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (i < steps.length - 1)
                      Expanded(
                        child: Container(width: 2, color: scheme.outline),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 24, bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          what,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (detail.isNotEmpty)
                          Text(
                            detail,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
