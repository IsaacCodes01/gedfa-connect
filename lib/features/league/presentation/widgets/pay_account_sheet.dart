import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/ghana_banks.dart';
import 'package:gedfa_connect/features/league/domain/pay_account.dart';
import 'package:gedfa_connect/features/league/presentation/widgets/bank_widgets.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';

/// BK1 + BK3: the chairman's "Where clubs pay" form, pulled up from the
/// bottom (Isaac, 22 Dec 2026: no small pop-up where you can't see what you
/// type). "Review and save" turns the same sheet into the check (BK3);
/// "Go back and fix" turns it back. True when saved.
Future<bool?> showPayAccountSheet(
  BuildContext context, {
  required PayAccount? current,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => PayAccountSheet(current: current),
  );
}

class PayAccountSheet extends ConsumerStatefulWidget {
  const PayAccountSheet({super.key, required this.current});

  /// What is saved now (null: nothing yet).
  final PayAccount? current;

  @override
  ConsumerState<PayAccountSheet> createState() => _PayAccountSheetState();
}

class _PayAccountSheetState extends ConsumerState<PayAccountSheet> {
  late GhanaBank? _bank = widget.current?.bank;
  late final _name = TextEditingController(
    text: widget.current?.accountName ?? '',
  );
  late final _number = TextEditingController(
    text: inGroupsOf4(widget.current?.accountNumber ?? ''),
  );
  late final _again = TextEditingController(
    text: inGroupsOf4(widget.current?.accountNumber ?? ''),
  );
  late final _branch = TextEditingController(
    text: widget.current?.branch ?? '',
  );

  /// false = the form (BK1), true = the check (BK3).
  bool _checking = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _number, _again, _branch]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The account as typed, or null while something is missing or wrong.
  PayAccount? get _typed {
    final bank = _bank;
    if (bank == null ||
        PayAccount.checkName(_name.text) != null ||
        PayAccount.checkNumber(_number.text) != null ||
        numbersMatch(_number.text, _again.text) != NumberMatch.match ||
        PayAccount.checkBranch(_branch.text) != null) {
      return null;
    }
    return PayAccount(
      bankId: bank.id,
      accountName: _name.text.trim(),
      accountNumber: digitsOnly(_number.text),
      branch: _branch.text.trim(),
    );
  }

  Future<void> _pickBank() async {
    final bank = await showBankPicker(context, selectedId: _bank?.id);
    if (bank != null && mounted) setState(() => _bank = bank);
  }

  Future<void> _save(PayAccount account) async {
    final me = ref.read(appUserProvider).value;
    if (me == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(leagueSettingsRepositoryProvider)
          .savePayAccount(account, before: widget.current, by: me);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final typed = _typed;

    return PopScope(
      // The phone's Back on the check goes back to the form first
      canPop: !_checking || _busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) setState(() => _checking = false);
      },
      child: SheetKeyboardSpace(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          // The sheet grows and shrinks with what it shows
          child: AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.04),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: _checking && typed != null
                  ? _Check(
                      key: const ValueKey('check'),
                      account: typed,
                      before: widget.current,
                      busy: _busy,
                      onSave: () => _save(typed),
                      onBack: () => setState(() => _checking = false),
                    )
                  : _form(typed),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(PayAccount? typed) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final match = numbersMatch(_number.text, _again.text);
    final numberOk = PayAccount.checkNumber(_number.text) == null;
    final good = isDark ? AppColors.darkGreen : AppColors.greenInk;
    final bad = isDark ? AppColors.darkError : AppColors.error;

    Widget label(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );

    final (hintIcon, hintText, hintColour) = switch (match) {
      NumberMatch.empty => (null, '', scheme.onSurfaceVariant),
      _ when !numberOk => (
        Icons.info_outline_rounded,
        'An account number has ${PayAccount.minDigits} to '
            '${PayAccount.maxDigits} digits',
        scheme.onSurfaceVariant,
      ),
      NumberMatch.match => (
        Icons.check_circle_rounded,
        'The two numbers match',
        good,
      ),
      NumberMatch.typing => (
        Icons.more_horiz_rounded,
        'Keep typing…',
        scheme.onSurfaceVariant,
      ),
      NumberMatch.different => (
        Icons.error_rounded,
        'The two numbers are different',
        bad,
      ),
    };

    void changed(String _) => setState(() {});
    final numberFormat = [_GroupsOf4Formatter()];

    return Column(
      key: const ValueKey('form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(
          'Where clubs pay',
          subtitle: 'GEDFA’s bank account for the season fee',
        ),
        label('Bank'),
        Material(
          color: scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: scheme.outline, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _busy ? null : _pickBank,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 10, 10),
              child: Row(
                children: [
                  BankLogo(bank: _bank),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _bank?.name ?? 'Choose the bank',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: _bank == null ? scheme.onSurfaceVariant : null,
                      ),
                    ),
                  ),
                  Text(
                    _bank == null ? 'Choose' : 'Change',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkLink : scheme.primary,
                    ),
                  ),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 20,
                    color: isDark ? AppColors.darkLink : scheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
        label('Account name'),
        TextField(
          controller: _name,
          enabled: !_busy,
          onChanged: changed,
          textCapitalization: TextCapitalization.words,
          maxLines: null,
          inputFormatters: [LengthLimitingTextInputFormatter(100)],
          decoration: const InputDecoration(
            hintText: 'Gomoa East District Football Association',
          ),
        ),
        label('Account number'),
        TextField(
          controller: _number,
          enabled: !_busy,
          onChanged: changed,
          keyboardType: TextInputType.number,
          inputFormatters: numberFormat,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 1.1,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          decoration: const InputDecoration(hintText: '1441 0001 2345 6'),
        ),
        label('Type the account number again'),
        TextField(
          controller: _again,
          enabled: !_busy,
          onChanged: changed,
          keyboardType: TextInputType.number,
          inputFormatters: numberFormat,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 1.1,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            enabledBorder: switch (match) {
              NumberMatch.match when numberOk => OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: good, width: 1.5),
              ),
              NumberMatch.different => OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: bad, width: 1.5),
              ),
              _ => null,
            },
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: hintIcon == null
              ? const SizedBox(height: 6, key: ValueKey('none'))
              : Padding(
                  key: ValueKey(hintText),
                  padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
                  child: Row(
                    children: [
                      Icon(hintIcon, size: 17, color: hintColour),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          hintText,
                          style: TextStyle(fontSize: 12, color: hintColour),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        label('Branch'),
        TextField(
          controller: _branch,
          enabled: !_busy,
          onChanged: changed,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          decoration: const InputDecoration(hintText: 'Kasoa'),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lock_rounded,
              size: 18,
              color: isDark ? AppColors.darkLink : scheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Only the chairman can change this. Every FA official gets a '
                'note in the bell when it changes.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: typed == null || typed == widget.current
              ? null
              : () {
                  FocusScope.of(context).unfocus();
                  setState(() => _checking = true);
                },
          child: const Text('Review and save'),
        ),
      ],
    );
  }
}

/// BK3: what clubs will see, and Was / Now.
class _Check extends StatelessWidget {
  const _Check({
    super.key,
    required this.account,
    required this.before,
    required this.busy,
    required this.onSave,
    required this.onBack,
  });

  final PayAccount account;
  final PayAccount? before;
  final bool busy;
  final VoidCallback onSave;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.darkPendingText : AppColors.pendingText;
    final before = this.before;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle(
          'Check before saving',
          subtitle:
              'This is exactly what clubs will see when they pay the season '
              'fee.',
        ),
        const SizedBox(height: 14),
        PayAccountCard(account: account, canCopy: false),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkPendingBg : AppColors.goldBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: 12.5, height: 1.5, color: ink),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  before == null
                      ? 'GEDFA’s first payment account'
                      : 'You are changing',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                if (before != null)
                  Text(
                    'Was: ${before.shortText}',
                    style: const TextStyle(
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: before == null ? 'New: ' : 'Now: ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: account.shortText),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Every FA official gets a note in the bell, and the change is kept '
          'in Recent changes.',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        BusyButton(
          label: 'Save payment account',
          busyLabel: 'Saving…',
          busy: busy,
          onPressed: onSave,
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: busy ? null : onBack,
          child: const Text('Go back and fix'),
        ),
      ],
    );
  }
}

/// The sheet's bold title and the grey line under it.
class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.title, {required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Digits only, shown in groups of 4 ("1441 0001 2345 6"), at most 20.
/// Letters can't be typed.
class _GroupsOf4Formatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = digitsOnly(newValue.text);
    if (digits.length > PayAccount.maxDigits) {
      digits = digits.substring(0, PayAccount.maxDigits);
    }
    final text = inGroupsOf4(digits);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
