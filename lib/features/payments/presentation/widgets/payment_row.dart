import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';

/// Colours for Confirmed (green), Waiting (gold) and Not found (red).
({Color bg, Color ink}) paymentTones(BuildContext context, PaymentStatus s) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return switch (s) {
    PaymentStatus.confirmed =>
      isDark
          ? (bg: AppColors.darkApprovedBg, ink: AppColors.darkApprovedText)
          : (bg: AppColors.approvedBg, ink: AppColors.approvedText),
    PaymentStatus.waiting =>
      isDark
          ? (bg: AppColors.darkPendingBg, ink: AppColors.darkPendingText)
          : (bg: AppColors.pendingBg, ink: AppColors.pendingText),
    PaymentStatus.notFound =>
      isDark
          ? (bg: AppColors.darkRejectedBg, ink: AppColors.darkRejectedText)
          : (bg: AppColors.rejectedBg, ink: AppColors.rejectedText),
  };
}

/// "GH₵ 500 · MoMo   12 Oct · receipt GEDFA-2026-0014   [CONFIRMED]"
/// (board R8).
class PaymentRow extends StatelessWidget {
  const PaymentRow({
    super.key,
    required this.payment,
    this.divider = true,
    this.solid = false,
  });

  final Payment payment;

  /// MS-b (Season fee): a solid coloured square with a white icon and a
  /// sentence-case pill ("Confirmed"), like the other More pages.
  final bool solid;

  /// A line above the row (not on the first one).
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final tones = paymentTones(context, payment.status);
    final amount = payment.amount;
    final when = payment.paidOn ?? payment.createdAt;

    final (IconData icon, String chip) = switch (payment.status) {
      PaymentStatus.confirmed => (Icons.check_rounded, 'Confirmed'),
      PaymentStatus.waiting => (Icons.schedule_rounded, 'Waiting'),
      PaymentStatus.notFound => (Icons.priority_high_rounded, 'Not found'),
    };

    final details = [
      if (when != null) formatDate(when),
      switch (payment.status) {
        PaymentStatus.confirmed => 'receipt ${payment.receiptNo ?? ''}',
        PaymentStatus.notFound => 'FA: "${payment.reason ?? ''}"',
        PaymentStatus.waiting =>
          payment.reference == null
              ? 'waiting for the FA'
              : 'ID ${payment.reference}',
      },
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: divider ? Border(top: BorderSide(color: scheme.outline)) : null,
      ),
      child: Row(
        children: [
          if (solid)
            ColourSquare(
              icon: icon,
              color: switch (payment.status) {
                PaymentStatus.confirmed => AppColors.greenInk,
                PaymentStatus.waiting => AppColors.goldInk,
                PaymentStatus.notFound => AppColors.error,
              },
              size: 34,
              glow: false,
            )
          else
            CircleAvatar(
              radius: 17,
              backgroundColor: tones.bg,
              child: Icon(icon, size: 18, color: tones.ink),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${amount == null ? 'Amount from FA records' : cedis(amount)}'
                  ' · ${payment.method.shortLabel}',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
                Text(
                  details,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: tones.bg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              solid ? chip : chip.toUpperCase(),
              style: TextStyle(
                color: tones.ink,
                fontSize: solid ? 10.5 : 11,
                fontWeight: FontWeight.w700,
                letterSpacing: solid ? 0 : 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
