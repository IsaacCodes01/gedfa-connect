import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';

/// The FA's green, light and dark.
({Color ink, Color bg, Color line}) feeGreens(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? (
            ink: AppColors.darkApprovedText,
            bg: AppColors.darkApprovedBg,
            line: AppColors.darkApprovedLine,
          )
        : (
            ink: AppColors.approvedText,
            bg: AppColors.approvedBg,
            line: AppColors.approvedLine,
          );

/// The green bar: how much of the season fee is confirmed.
class FeeBar extends StatelessWidget {
  const FeeBar({super.key, required this.summary, this.height = 8});

  final FeeSummary summary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: summary.progress,
        minHeight: height,
        color: feeGreens(context).line,
        backgroundColor: scheme.outline.withValues(alpha: 0.4),
        // The spoken value must be a number: the bar says its own percent
        semanticsLabel:
            'Season fee paid: '
            '${cedis(summary.confirmed)} of ${cedis(summary.fee)}',
      ),
    );
  }
}
