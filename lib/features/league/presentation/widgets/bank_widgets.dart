import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/league/domain/ghana_banks.dart';
import 'package:gedfa_connect/features/league/domain/pay_account.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';

/// The bank's logo on a white 3:2 tile (white in dark mode too: the logos
/// are drawn for white). No logo file: the bank's colour with its initials
/// (BK2).
class BankLogo extends StatelessWidget {
  const BankLogo({super.key, required this.bank, this.width = 54});

  final GhanaBank? bank;
  final double width;

  @override
  Widget build(BuildContext context) {
    final bank = this.bank;
    final height = width * 0.7;
    final radius = BorderRadius.circular(width * 0.2);

    Widget badge() => Container(
      alignment: Alignment.center,
      color: bank?.colour ?? AppColors.tileSlate,
      child: Text(
        bank?.initials ?? '?',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: width * 0.22,
          letterSpacing: 0.3,
        ),
      ),
    );

    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        border: Border.all(color: AppColors.border),
      ),
      child: bank == null
          ? badge()
          : Padding(
              padding: EdgeInsets.symmetric(
                horizontal: width * 0.09,
                vertical: height * 0.1,
              ),
              child: Image.asset(
                bank.logoAsset,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => badge(),
              ),
            ),
    );
  }
}

/// The card clubs see (BK3, BK4): logo, bank and branch, account name and
/// number. [canCopy]: Copy buttons (the clubs' screens); the chairman's
/// check sheet shows the card without them. [teamName] fills the reference
/// line ("write Royal Unique FC"); null = "your team's name" (registration).
class PayAccountCard extends StatelessWidget {
  const PayAccountCard({
    super.key,
    required this.account,
    this.teamName,
    this.canCopy = true,
  });

  final PayAccount account;
  final String? teamName;
  final bool canCopy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = scheme.onSurfaceVariant;
    final small = TextStyle(fontSize: 11.5, color: muted);
    final team = teamName?.trim() ?? '';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkCardBorder : AppColors.cardBorder,
        ),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: AppColors.softShadow,
                  blurRadius: 18,
                  offset: Offset(0, 6),
                  spreadRadius: -10,
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              BankLogo(bank: account.bank, width: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.bankName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    Text(
                      '${account.branch} branch',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: scheme.outline),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Account name', style: small),
                    Text(
                      account.accountName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (canCopy) ...[
                const SizedBox(width: 10),
                CopyPill(
                  text: account.accountName,
                  what: 'Account name',
                  solid: false,
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Account number', style: small),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        account.numberText,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (canCopy) ...[
                const SizedBox(width: 10),
                // The number without spaces: banking apps want digits only
                CopyPill(
                  text: account.accountNumber,
                  what: 'Account number',
                  solid: true,
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkInfoBg : AppColors.infoBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.edit_note_rounded,
                  size: 19,
                  color: isDark ? AppColors.darkLink : scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: 'Reference: write ',
                      children: [
                        TextSpan(
                          text: team.isEmpty ? "your team's name" : team,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const TextSpan(text: " so GEDFA knows it's you."),
                      ],
                    ),
                    style: const TextStyle(fontSize: 12.5, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Copy" → a green "Copied" for 2 seconds, and a toast.
class CopyPill extends StatefulWidget {
  const CopyPill({
    super.key,
    required this.text,
    required this.what,
    required this.solid,
  });

  final String text;

  /// "Account number" → "Account number copied"
  final String what;

  /// Navy (the number, copied most) or outlined (the name).
  final bool solid;

  @override
  State<CopyPill> createState() => _CopyPillState();
}

class _CopyPillState extends State<CopyPill> {
  bool _done = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    AppToast.success(context, '${widget.what} copied');
    setState(() => _done = true);
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _done = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (bg, ink, edge) = _done
        ? (
            isDark ? AppColors.darkApprovedBg : AppColors.approvedBg,
            isDark ? AppColors.darkApprovedText : AppColors.approvedText,
            Colors.transparent,
          )
        : widget.solid
        ? (
            isDark ? AppColors.darkPrimary : AppColors.navy,
            Colors.white,
            Colors.transparent,
          )
        : (
            scheme.surface,
            isDark ? AppColors.darkLink : AppColors.navy,
            scheme.outline,
          );

    return Semantics(
      button: true,
      label: 'Copy ${widget.what.toLowerCase()}',
      child: OutlinedButton.icon(
        onPressed: _copy,
        style: OutlinedButton.styleFrom(
          // The theme makes buttons full-width; this one sits in a row
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const StadiumBorder(),
          backgroundColor: bg,
          foregroundColor: ink,
          side: BorderSide(color: edge, width: 1.5),
        ),
        icon: Icon(
          _done ? Icons.check_rounded : Icons.content_copy_rounded,
          size: 16,
        ),
        label: Text(
          _done ? 'Copied' : 'Copy',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// The numbered steps under the card: "1 Pay at the bank…", "2 …".
class PaySteps extends StatelessWidget {
  const PaySteps({super.key, required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, step) in steps.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkPrimary : AppColors.navy,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      step,
                      style: const TextStyle(fontSize: 13, height: 1.45),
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

/// BK4b: no account yet, so clubs are told not to pay anyone.
class NoPayAccountCard extends StatelessWidget {
  const NoPayAccountCard({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 22),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkCardBorder : AppColors.cardBorder,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkNavPill : AppColors.navPill,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.account_balance_rounded,
              size: 30,
              color: isDark ? AppColors.darkLink : AppColors.deepBlue,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            "GEDFA hasn't set its bank account yet",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            "The chairman adds it soon. Please don't pay anyone until it "
            'shows here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// BK2: "Choose the bank". A sheet that pulls up, with search; returns
/// the bank tapped (null when closed).
Future<GhanaBank?> showBankPicker(BuildContext context, {String? selectedId}) {
  return showModalBottomSheet<GhanaBank>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _BankPicker(selectedId: selectedId),
  );
}

class _BankPicker extends StatefulWidget {
  const _BankPicker({this.selectedId});

  final String? selectedId;

  @override
  State<_BankPicker> createState() => _BankPickerState();
}

class _BankPickerState extends State<_BankPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hits = searchBanks(_query);

    return SheetKeyboardSpace(
      child: SizedBox(
        // Tall enough for most of the list; the list scrolls inside
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Choose the bank',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search banks',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: isDark
                      ? AppColors.darkField
                      : AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: hits.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.only(top: 28),
                      child: Text(
                        'No bank called "${_query.trim()}"',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                      itemCount: hits.length,
                      itemBuilder: (context, i) {
                        final bank = hits[i];
                        final chosen = bank.id == widget.selectedId;
                        return Material(
                          color: chosen
                              ? (isDark
                                    ? AppColors.darkNavPill
                                    : AppColors.navPill)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.of(context).pop(bank),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              child: Row(
                                children: [
                                  BankLogo(bank: bank),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          bank.name,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: chosen
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          bank.initials,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (chosen)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: isDark
                                          ? AppColors.darkLink
                                          : scheme.primary,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
              child: Text(
                "${ghanaBanks.length} banks · a missing logo shows the bank's "
                'initials instead',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// BK5: "Before" (grey) and "Now" (green) boxes with the small logos, then
/// the account name.
class PayAccountBeforeNow extends StatelessWidget {
  const PayAccountBeforeNow({super.key, required this.change});

  final PayAccountChange change;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final before = change.before;

    Widget box({
      required String heading,
      required PayAccount? account,
      required Color bg,
      required Color ink,
    }) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: ink,
              ),
            ),
            const SizedBox(height: 6),
            if (account == null)
              Text(
                'Not set',
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              )
            else ...[
              Row(
                children: [
                  BankLogo(bank: account.bank, width: 34),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      account.bank?.shortName ?? account.bankName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              OneLine(
                Text(
                  account.numberText,
                  style: const TextStyle(
                    fontSize: 12.5,
                    letterSpacing: 0.4,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                '${account.branch} branch',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              box(
                heading: 'Before',
                account: before,
                bg: isDark ? AppColors.darkSoftFill : AppColors.softFill,
                ink: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              box(
                heading: 'Now',
                account: change.after,
                bg: isDark ? AppColors.darkApprovedBg : AppColors.approvedBg,
                ink: isDark
                    ? AppColors.darkApprovedText
                    : AppColors.approvedText,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Account name: ${change.after.accountName}',
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// The amber "Didn't expect this? Call the chairman before any club pays."
class CallTheChairmanNote extends StatelessWidget {
  const CallTheChairmanNote({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkPendingText : AppColors.pendingText;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkPendingBg : AppColors.goldBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.call_rounded, size: 19, color: ink),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              "Didn't expect this? Call the chairman before any club pays.",
              style: TextStyle(fontSize: 12.5, height: 1.45, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}
