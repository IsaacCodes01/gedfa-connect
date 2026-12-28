import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';

/// One question's answers side by side in one box, the chosen one coloured
/// with a line under it (mockup 4d): green, or gold or red when [toneOf]
/// says so. A tap on the chosen one takes the answer back.
class AnswerBoxes<T extends Object> extends StatelessWidget {
  const AnswerBoxes({
    super.key,
    required this.question,
    required this.options,
    required this.value,
    required this.onChanged,
    this.toneOf,
    this.columns,
  });

  /// For a screen reader.
  final String question;
  final Map<T, String> options;
  final T? value;

  /// Null: can't be changed now.
  final ValueChanged<T?>? onChanged;

  /// Green when it isn't given.
  final AccentTone Function(T)? toneOf;

  /// How many beside each other; null = all of them.
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outline;
    final all = options.entries.toList();
    final perRow = columns ?? all.length;
    return Semantics(
      container: true,
      label: question,
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: line),
        ),
        child: Column(
          children: [
            for (var row = 0; row < all.length; row += perRow) ...[
              if (row > 0) Divider(height: 1, thickness: 1, color: line),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, option)
                        in all.skip(row).take(perRow).indexed) ...[
                      if (i > 0)
                        VerticalDivider(width: 1, thickness: 1, color: line),
                      Expanded(child: _box(context, option.key, option.value)),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _box(BuildContext context, T option, String label) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final chosen = option == value;
    // The words, what is behind them, and the line under them
    final (ink, back, line) = switch (toneOf?.call(option)) {
      AccentTone.red =>
        dark
            ? (
                AppColors.darkRejectedText,
                AppColors.darkRejectedBg,
                AppColors.darkError,
              )
            : (AppColors.rejectedText, AppColors.rejectedBg, AppColors.error),
      AccentTone.gold =>
        dark
            ? (
                AppColors.darkPendingText,
                AppColors.darkPendingBg,
                AppColors.goldDeep,
              )
            : (AppColors.pendingText, AppColors.pendingBg, AppColors.goldDeep),
      _ =>
        dark
            ? (
                AppColors.darkApprovedText,
                AppColors.darkApprovedBg,
                AppColors.darkGreen,
              )
            : (AppColors.approvedText, AppColors.approvedBg, AppColors.greenInk),
    };
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: chosen,
      child: InkWell(
        onTap: onChanged == null
            ? null
            : () => onChanged!(chosen ? null : option),
        child: Ink(
          color: chosen ? back : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              border: Border(
                // The same above, so the words stay centred
                top: const BorderSide(color: Colors.transparent, width: 3),
                bottom: BorderSide(
                  color: chosen ? line : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.25,
                fontWeight: chosen ? FontWeight.w600 : FontWeight.w500,
                color: chosen
                    ? ink
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
