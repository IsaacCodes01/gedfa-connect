import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';

/// One question's answers side by side in one box, the chosen one green
/// with a line under it (mockup 4d, FM4). A tap on the chosen one takes the
/// answer back.
class AnswerBoxes<T extends Object> extends StatelessWidget {
  const AnswerBoxes({
    super.key,
    required this.question,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// For a screen reader.
  final String question;
  final Map<T, String> options;
  final T? value;

  /// Null: can't be changed now.
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? AppColors.darkApprovedText : AppColors.approvedText;
    final line = dark ? AppColors.darkGreen : AppColors.greenInk;
    return Semantics(
      container: true,
      label: question,
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outline),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, MapEntry(key: option, value: label))
                  in options.entries.indexed) ...[
                if (i > 0)
                  VerticalDivider(width: 1, thickness: 1, color: scheme.outline),
                Expanded(
                  child: Semantics(
                    inMutuallyExclusiveGroup: true,
                    checked: option == value,
                    child: InkWell(
                      onTap: onChanged == null
                          ? null
                          : () => onChanged!(option == value ? null : option),
                      child: Ink(
                        color: option != value
                            ? null
                            : dark
                            ? AppColors.darkApprovedBg
                            : AppColors.approvedBg,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 46),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              // The same above, so the words stay centred
                              top: const BorderSide(
                                color: Colors.transparent,
                                width: 3,
                              ),
                              bottom: BorderSide(
                                color: option == value
                                    ? line
                                    : Colors.transparent,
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
                              fontWeight: option == value
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: option == value ? ink : scheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
