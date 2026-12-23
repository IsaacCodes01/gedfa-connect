import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';

/// BK2 (Isaac, 22 Dec 2026): where you **type a lot**, the box slides up
/// from the bottom instead of a small pop-up in the middle, and rides on
/// top of the keyboard, so every word you type stays in sight. Short
/// answers (an amount, the fee, Yes / No) stay pop-ups.
///
/// The sheet is only as tall as what it shows; a drag down, a tap on the
/// dark part or the phone's Back closes it (null).
Future<T?> showSlideUpSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SheetKeyboardSpace(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Builder(builder: builder),
      ),
    ),
  );
}

/// S11g (Isaac, 23 Dec 2026): what a sheet you type in sits in. Tapping a
/// box on a phone browser used to send the sheet past the top of the
/// screen. Now it is lifted over the keyboard **once** (by the keyboard's
/// height, on every platform), and it is never taller than what you can
/// see: the screen less the keyboard, the status bar and [sheetTopGap].
/// The [child] (usually a scroll view) scrolls inside when it is longer.
///
/// [padding] is the sheet's own space around its content; the keyboard's
/// height is added to its bottom here, so a sheet never adds it itself.
class SheetKeyboardSpace extends StatelessWidget {
  const SheetKeyboardSpace({
    super.key,
    this.padding = EdgeInsets.zero,
    required this.child,
  });

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: padding.copyWith(bottom: padding.bottom + keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: sheetMaxHeight(
            MediaQuery.sizeOf(context).height,
            keyboard: keyboard,
            top: MediaQuery.paddingOf(context).top,
            padding: padding.vertical,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// The room above a sheet: its drag handle (48) and a margin, so its top
/// always stays in sight.
const sheetTopGap = 72.0;

/// How tall a sheet's content may be (S11g): the screen less the keyboard,
/// the status bar, [sheetTopGap] and the sheet's own padding; never under
/// 120, so a tiny phone still shows a line or two to scroll.
double sheetMaxHeight(
  double screen, {
  required double keyboard,
  double top = 0,
  double padding = 0,
}) => math.max(120, screen - keyboard - top - sheetTopGap - padding);

/// The sheet's top: a coloured icon square, the bold title and a grey line
/// under it ("Royal Unique FC v Ojobi Rangers").
class SlideUpSheetHeader extends StatelessWidget {
  const SlideUpSheetHeader({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = AccentTone.blue,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final AccentTone tone;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtitle = this.subtitle;
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: tone.background(isDark),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, size: 24, color: tone.foreground(isDark)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              if (subtitle != null && subtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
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

/// The two buttons at the bottom, side by side: "Keep it" and the action
/// ("Cancel match"), red when it can't be undone. [onAction] null = grey
/// (something is still missing).
class SlideUpSheetButtons extends StatelessWidget {
  const SlideUpSheetButtons({
    super.key,
    required this.action,
    required this.onAction,
    this.cancel = 'Cancel',
    this.danger = false,
  });

  final String action;
  final VoidCallback? onAction;
  final String cancel;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final red = isDark ? AppColors.darkDangerFill : AppColors.ghanaRed;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: OneLine(Text(cancel)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            onPressed: onAction,
            style: danger
                ? FilledButton.styleFrom(
                    backgroundColor: red,
                    foregroundColor: Colors.white,
                  )
                : null,
            child: OneLine(Text(action)),
          ),
        ),
      ],
    );
  }
}

/// One long text, in a sheet that slides up: the reason to cancel a match,
/// the player-check note, "Can't make it", the FA's email, office and
/// directions. Pops the trimmed text (may be '' when [minLength] is 0), or
/// null when closed.
Future<String?> showTextSheet(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? subtitle,
  AccentTone tone = AccentTone.blue,
  String? message,
  required String label,
  String initial = '',
  String? hint,
  String? helper,
  int minLength = 0,
  int maxLength = 200,
  String? Function(String)? validate,
  TextInputType keyboard = TextInputType.multiline,
  TextCapitalization capitalization = TextCapitalization.sentences,
  required String action,
  String cancel = 'Cancel',
  bool danger = false,
}) {
  return showSlideUpSheet<String>(
    context,
    builder: (_) => _TextSheet(
      icon: icon,
      title: title,
      subtitle: subtitle,
      tone: tone,
      message: message,
      label: label,
      initial: initial,
      hint: hint,
      helper: helper,
      minLength: minLength,
      maxLength: maxLength,
      validate: validate,
      keyboard: keyboard,
      capitalization: capitalization,
      action: action,
      cancel: cancel,
      danger: danger,
    ),
  );
}

class _TextSheet extends StatefulWidget {
  const _TextSheet({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.message,
    required this.label,
    required this.initial,
    required this.hint,
    required this.helper,
    required this.minLength,
    required this.maxLength,
    required this.validate,
    required this.keyboard,
    required this.capitalization,
    required this.action,
    required this.cancel,
    required this.danger,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final AccentTone tone;
  final String? message;
  final String label;
  final String initial;
  final String? hint;
  final String? helper;
  final int minLength;
  final int maxLength;
  final String? Function(String)? validate;
  final TextInputType keyboard;
  final TextCapitalization capitalization;
  final String action;
  final String cancel;
  final bool danger;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _text = TextEditingController(text: widget.initial);
  final _focus = FocusNode();
  Animation<double>? _slide;

  @override
  void initState() {
    super.initState();
    // S11g: the keyboard opens once the sheet has finished sliding up, not
    // during the slide (that made phone browsers move the page as well)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final slide = ModalRoute.of(context)?.animation;
      if (slide == null || slide.isCompleted) {
        _focus.requestFocus();
      } else {
        _slide = slide..addStatusListener(_slid);
      }
    });
  }

  void _slid(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _slide?.removeStatusListener(_slid);
    _slide = null;
    if (mounted) _focus.requestFocus();
  }

  @override
  void dispose() {
    _slide?.removeStatusListener(_slid);
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _text.text.trim();
    final error = value.isEmpty ? null : widget.validate?.call(value);
    final ok = value.length >= widget.minLength && error == null;
    final message = widget.message;
    final oneLine = widget.keyboard != TextInputType.multiline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlideUpSheetHeader(
          icon: widget.icon,
          title: widget.title,
          subtitle: widget.subtitle,
          tone: widget.tone,
        ),
        if (message != null) ...[
          const SizedBox(height: 12),
          Text(message, style: const TextStyle(fontSize: 13.5, height: 1.5)),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 16, 2, 6),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        TextField(
          controller: _text,
          focusNode: _focus,
          // Room for the buttons under the box when it scrolls into view
          scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
          keyboardType: widget.keyboard,
          textCapitalization: widget.capitalization,
          // The box grows with the words, so all of it stays in sight
          minLines: oneLine ? 1 : 2,
          maxLines: oneLine ? 4 : 8,
          inputFormatters: [
            LengthLimitingTextInputFormatter(widget.maxLength),
            // An email or a place has no line breaks
            if (oneLine) FilteringTextInputFormatter.deny(RegExp('\n')),
          ],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: widget.hint,
            helperText: error == null ? widget.helper : null,
            helperMaxLines: 3,
            errorText: error,
            counterText: '${_text.text.length} / ${widget.maxLength}',
          ),
        ),
        const SizedBox(height: 16),
        SlideUpSheetButtons(
          action: widget.action,
          cancel: widget.cancel,
          danger: widget.danger,
          onAction: ok ? () => Navigator.of(context).pop(value) : null,
        ),
      ],
    );
  }
}
