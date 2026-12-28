import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';

/// "Sat 19 Dec, 5:32 pm"
String sentWhen(DateTime d) => '${formatShortDate(d)}, ${formatTime(d)}';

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

  @override
  Widget build(BuildContext context) {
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
      (true, 'Signed by you', sentWhen(signedAt)),
      (
        there,
        there ? 'With GEDFA' : 'On its way',
        there
            ? sentWhen(sent.sentAt ?? sent.signedAt)
            : due == null
            ? ''
            : late_
            ? 'It was due ${sentWhen(due)}'
            : 'It counts as in time: you signed before ${sentWhen(due)}',
      ),
      (
        sent?.isApproved ?? false,
        (sent?.isApproved ?? false) ? 'Approved by the FA' : 'The FA checks it',
        sent?.approvedAt != null
            ? sentWhen(sent!.approvedAt!)
            : 'Approved, or sent back to you with a reason',
      ),
    ];
    return SentStepsView(
      icon: icon,
      colour: colour,
      title: title,
      line: line,
      steps: steps,
    );
  }
}

/// What happened to a signed report: a big round sign, a few words, and
/// the steps it has passed.
class SentStepsView extends StatelessWidget {
  const SentStepsView({
    super.key,
    required this.icon,
    required this.colour,
    required this.title,
    required this.line,
    required this.steps,
  });

  final IconData icon;
  final Color colour;
  final String title;
  final String line;

  /// Done?, what, when.
  final List<(bool, String, String)> steps;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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

/// The same for the commissioner's report (4d4, mockup CR2): on its way,
/// with GEDFA, read.
class CommissionerSentSteps extends StatelessWidget {
  const CommissionerSentSteps({
    super.key,
    required this.signedAt,
    required this.dueAt,
    this.sent,
    this.refused = false,
  });

  final DateTime signedAt;
  final DateTime dueAt;

  /// Null while it is still on this phone.
  final SentCommissionerReport? sent;
  final bool refused;

  @override
  Widget build(BuildContext context) {
    final sent = this.sent;
    final isRead = sent?.isRead ?? false;
    final (icon, colour, title, line) = refused
        ? (
            Icons.priority_high_rounded,
            AppColors.cardRed,
            "GEDFA didn't take it",
            'It is safe on this phone. The FA may have changed the match or '
                'its officials. Try again, or open it to correct it.',
          )
        : sent == null
        ? (
            Icons.schedule_rounded,
            AppColors.goldInk,
            'Signed. Waiting for signal',
            'It goes by itself as soon as this phone is online. You can close '
                'the app.',
          )
        : isRead
        ? (
            Icons.check_rounded,
            AppColors.ghanaGreen,
            'The FA has read it',
            'Thank you. Nothing more to do.',
          )
        : (
            Icons.check_rounded,
            AppColors.ghanaGreen,
            'Sent to GEDFA',
            'Thank you. Only the FA can read it.',
          );
    return SentStepsView(
      icon: icon,
      colour: colour,
      title: title,
      line: line,
      steps: [
        (true, 'Signed by you', sentWhen(signedAt)),
        (
          sent != null,
          sent == null ? 'On its way' : 'With GEDFA',
          sent != null
              ? sentWhen(sent.sentAt ?? sent.signedAt)
              : signedAt.isAfter(dueAt)
              ? 'It was due ${sentWhen(dueAt)}'
              : 'It counts as in time: you signed before ${sentWhen(dueAt)}',
        ),
        (
          isRead,
          isRead ? 'Read' : 'The FA reads it',
          isRead
              ? [
                  ?sent!.readByName,
                  if (sent.readAt case final at?) sentWhen(at),
                ].join(', ')
              : 'If something is unclear, it comes back to you with a reason',
        ),
      ],
    );
  }
}

/// The FA's reason, on a report it sent back.
class SentBackBanner extends StatelessWidget {
  const SentBackBanner({super.key, required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = AccentTone.gold.foreground(dark);
    return ColoredBox(
      color: AccentTone.gold.background(dark),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.reply_rounded, size: 20, color: ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'The FA sent it back: "$reason". Correct it, then sign and '
                'send it again.',
                style: TextStyle(fontSize: 13, height: 1.45, color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
