import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/pitch_lines_painter.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/payments/presentation/widgets/payment_row.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:go_router/go_router.dart';

/// Board R8: the team's season fee (More › Season fee). How much is
/// confirmed, what is left, every payment with its receipt or the FA's
/// reason, and "Add a payment". MS-b (mockup S6, Isaac 21 Dec 2026): the
/// navy hero card with the ring and the MoMo number to copy.
class SeasonFeeScreen extends ConsumerWidget {
  const SeasonFeeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(myTeamProvider).value;
    // The fee is kept under the account that registered the team
    final uid =
        team?.requestUid ?? ref.watch(authStateProvider).value?.uid ?? '';
    final summary =
        ref.watch(feeSummaryProvider(uid)).value ??
        FeeSummary(confirmed: 0, fee: Season.fee);
    final paymentsAsync = ref.watch(clubPaymentsProvider(uid));

    return Scaffold(
      appBar: GedfaAppBar(title: 'Season fee', subtitle: team?.name),
      bottomNavigationBar: summary.isPaid
          ? null
          : _BottomButton(onPressed: () => context.push(Routes.teamAddPayment)),
      body: paymentsAsync.when(
        loading: () => const LoadingView(message: 'Loading your payments…'),
        error: (error, _) => ErrorView(message: appErrorMessage(error)),
        data: (payments) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            ResponsiveCenter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EnterUp(
                    index: 0,
                    child: _FeeHero(summary: summary, teamName: team?.name),
                  ),
                  const SizedBox(height: 14),
                  EnterUp(index: 1, child: _Banner(summary: summary)),
                  const SizedBox(height: 22),
                  const SectionTitle('Payments'),
                  EnterUp(
                    index: 2,
                    child: payments.isEmpty
                        ? const SoftCard(children: [_NoPayments()])
                        : SoftCard(
                            children: [
                              for (final payment in payments)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: PaymentRow(
                                    payment: payment,
                                    divider: false,
                                    solid: true,
                                  ),
                                ),
                            ],
                          ),
                  ),
                  const HintLine(
                    icon: Icons.info_outline_rounded,
                    text: 'Only confirmed payments count toward the fee.',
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

/// The navy card (green once fully paid): a big ring with the % paid,
/// "GH₵ 600 of 1,000", a gold "GH₵ 400 left" pill, and the MoMo number
/// with Copy until the fee is paid.
class _FeeHero extends StatelessWidget {
  const _FeeHero({required this.summary, this.teamName});

  final FeeSummary summary;
  final String? teamName;

  @override
  Widget build(BuildContext context) {
    final paid = summary.isPaid;
    final percent = (summary.progress * 100).round();
    final colours = paid
        ? const [
            AppColors.approvedText,
            AppColors.greenInk,
            AppColors.greenGlow,
          ]
        : AppColors.heroGradient;
    final ringCentre = (paid ? AppColors.approvedText : AppColors.navy)
        .withValues(alpha: 0.85);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colours,
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: PitchLinesPainter()),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 86,
                      height: 86,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: summary.progress,
                              strokeWidth: 10,
                              color: paid
                                  ? AppColors.darkApprovedText
                                  : AppColors.ghanaGold,
                              backgroundColor: AppColors.glassWhite,
                              semanticsLabel: 'Season fee paid',
                              semanticsValue: '$percent%',
                            ),
                          ),
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: ringCentre,
                              shape: BoxShape.circle,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$percent%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const Text(
                                  'paid',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [
                              '${Season.label(Season.current)} season',
                              ?teamName,
                            ].join(' · '),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              text: cedis(summary.confirmed),
                              children: [
                                TextSpan(
                                  text:
                                      ' of ${cedis(summary.fee).substring(4)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.ghanaGold,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (paid) ...[
                                  const Icon(
                                    Icons.check_rounded,
                                    size: 13,
                                    color: AppColors.navy,
                                  ),
                                  const SizedBox(width: 3),
                                ],
                                Text(
                                  paid
                                      ? 'Fully paid'
                                      : '${cedis(summary.left)} left',
                                  style: const TextStyle(
                                    color: AppColors.navy,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!paid) ...[const SizedBox(height: 14), const _MomoBox()],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Pay to GEDFA 024 123 4567 [Copy]" inside the hero card.
class _MomoBox extends StatelessWidget {
  const _MomoBox();

  @override
  Widget build(BuildContext context) {
    final number = Season.momoNumber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.glassWhite,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.momoYellow,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Text(
              'MoMo',
              style: TextStyle(
                color: AppColors.navy,
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pay to GEDFA',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
                Text(
                  number,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: number));
              if (context.mounted) {
                AppToast.success(context, 'MoMo number copied');
              }
            },
            style: FilledButton.styleFrom(
              // The theme makes buttons full-width; this one sits in a row
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: const StadiumBorder(),
              backgroundColor: Colors.white,
              foregroundColor: AppColors.navy,
              textStyle: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Copy'),
          ),
        ],
      ),
    );
  }
}

/// No payments yet: a receipt icon and a short line.
class _NoPayments extends StatelessWidget {
  const _NoPayments();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_rounded,
            size: 34,
            color: scheme.primary.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 6),
          const Text(
            'No payments yet',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          Text(
            'Add a payment once you have paid GEDFA.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Gold reminder while something is left, a soft blue thank-you once it
/// is all paid.
class _Banner extends StatelessWidget {
  const _Banner({required this.summary});

  final FeeSummary summary;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final (bg, ink) = summary.isPaid
        ? (isDark ? AppColors.darkNavPill : AppColors.navPill, scheme.onSurface)
        : isDark
        ? (AppColors.darkPendingBg, AppColors.darkPendingText)
        : (AppColors.goldBg, AppColors.pendingText);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            summary.isPaid
                ? Icons.celebration_rounded
                : Icons.notifications_rounded,
            size: 18,
            color: ink,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              summary.isPaid
                  ? TextSpan(
                      children: [
                        TextSpan(
                          text:
                              'Fully paid for '
                              '${Season.label(Season.current)}. ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const TextSpan(text: 'Thank you!'),
                      ],
                    )
                  : const TextSpan(
                      text:
                          'We remind you every 3 days until the fee is '
                          'fully paid. The FA can also send a reminder.',
                    ),
              style: TextStyle(fontSize: 12.5, height: 1.5, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomButton extends StatelessWidget {
  const _BottomButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: FilledButton.icon(
                onPressed: onPressed,
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add a payment'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
