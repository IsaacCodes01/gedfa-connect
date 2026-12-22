import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/widgets/loading.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/pay_account.dart';
import 'package:gedfa_connect/features/league/presentation/widgets/bank_widgets.dart';

/// GEDFA's bank account, live from `settings/league` (null: not set yet).
/// Null while it loads too; [WhereToPay] waits for it instead.
final payAccountProvider = Provider<AsyncValue<PayAccount?>>((ref) {
  return ref.watch(leagueSettingsProvider).whenData((s) => s.payAccount);
});

/// The steps under the card on More › Season fee (BK4).
const seasonFeeSteps = [
  'Pay at the bank or in your bank app. You can pay in parts.',
  "Tap \"I've paid · add the slip\": add the amount and a photo of the slip "
      'or receipt. GEDFA confirms it.',
];

/// Registration's payment step (Isaac, 22 Dec 2026: show how to pay).
const registrationSteps = [
  "Pay at the bank or in your bank app, with your team's name as the "
      'reference. You can pay in parts.',
  'Below, choose "Bank transfer or deposit" and write the transaction ID or '
      'slip number, the amount and the date. Add a photo of the slip or '
      'receipt.',
  'Send your registration. GEDFA checks the payment against its bank '
      'statement and gives you a receipt number in More › Season fee.',
];

/// Add a payment, after the club has paid (Isaac: show it there too).
const addPaymentSteps = [
  'Paid into the account above? Choose "Bank transfer or deposit" below.',
  'Write the transaction ID or slip number, the amount and the date, and '
      'add a photo of the slip or receipt.',
  'GEDFA checks it against its bank statement and confirms it, with a '
      'receipt number.',
];

/// "Pay into GEDFA's bank account": the card (BK4, Copy buttons) and the
/// numbered [steps], or BK4b when the chairman hasn't set it yet.
class WhereToPay extends ConsumerWidget {
  const WhereToPay({super.key, required this.steps, this.teamName});

  final List<String> steps;

  /// For the reference line; null before the team has a name.
  final String? teamName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(payAccountProvider)
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: LoadingLine(message: "Loading GEDFA's bank account…"),
          ),
          // Offline with nothing saved on the phone: say not set, so nobody
          // pays from an old number
          error: (_, _) => const NoPayAccountCard(),
          data: (account) => account == null
              ? const NoPayAccountCard()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PayAccountCard(account: account, teamName: teamName),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: PaySteps(steps: steps),
                    ),
                  ],
                ),
        );
  }
}
