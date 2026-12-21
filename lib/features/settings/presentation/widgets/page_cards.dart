import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';

// MS-a (mockup S5, Isaac 21 Dec 2026): the cards that My profile, Settings
// and About are made of, in the More screen's style (solid coloured icons,
// a small label over the value, pill buttons).

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// A white card with rounded corners, a soft shadow and a thin line
/// between its rows.
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.children, this.header});

  final List<Widget> children;

  /// A band across the top (Settings › Notifications: "coming before the
  /// pilot").
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final line = dark ? AppColors.darkCardBorder : AppColors.cardBorder;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: dark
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
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?header,
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: line),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// One row of a [SoftCard]: a solid coloured square, a small grey [label]
/// over the [value] (or a bold [title] over a grey [subtitle]), something
/// under it ([below], e.g. the "✓ Confirmed" pill) and [trailing] (a pill
/// button, a switch or a `>`).
class ValueRow extends StatelessWidget {
  const ValueRow({
    super.key,
    required this.icon,
    required this.color,
    this.label,
    this.value,
    this.title,
    this.subtitle,
    this.below,
    this.trailing,
    this.onTap,
    this.valueStyle,
    this.dimmed = false,
  });

  final IconData icon;
  final Color color;

  /// Small grey line above [value] ("Email").
  final String? label;
  final String? value;

  /// Bold line above [subtitle] ("Data saver").
  final String? title;
  final String? subtitle;
  final Widget? below;
  final Widget? trailing;
  final VoidCallback? onTap;
  final TextStyle? valueStyle;

  /// Greyed out (a setting that isn't built yet).
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final bold = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurface,
    );
    final small = TextStyle(fontSize: 11.5, color: muted, height: 1.35);

    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          ColourSquare(icon: icon, color: color, size: 34, glow: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label != null) Text(label!, style: small),
                if (value != null)
                  Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bold.merge(valueStyle),
                  ),
                if (title != null) Text(title!, style: bold),
                if (subtitle != null) Text(subtitle!, style: small),
                if (below != null) ...[const SizedBox(height: 3), below!],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );

    final body = dimmed ? Opacity(opacity: 0.6, child: row) : row;
    return onTap == null ? body : InkWell(onTap: onTap, child: body);
  }
}

/// A small soft-blue pill button ("Edit", "Change").
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// A small spinner in place of the word while it works.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return FilledButton.tonal(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        // The theme makes buttons full-width; this one sits in a row.
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const StadiumBorder(),
        backgroundColor: dark ? AppColors.darkNavPill : AppColors.navPill,
        foregroundColor: dark ? AppColors.darkLink : AppColors.deepBlue,
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      child: busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}

/// A small coloured status pill: green ("✓ Confirmed") or gold.
class StatusPill extends StatelessWidget {
  const StatusPill.ok(this.label, {super.key, this.tick = true}) : good = true;
  const StatusPill.waiting(this.label, {super.key})
    : good = false,
      tick = false;

  final String label;
  final bool good;

  /// The ✓ before a green label (none on a card's tag).
  final bool tick;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return MiniPill(
      label,
      icon: tick ? Icons.check_rounded : null,
      background: good
          ? (dark ? AppColors.darkApprovedBg : AppColors.approvedBg)
          : (dark ? AppColors.darkPendingBg : AppColors.goldBg),
      foreground: good
          ? (dark ? AppColors.darkApprovedText : AppColors.approvedText)
          : (dark ? AppColors.darkPendingText : AppColors.pendingText),
    );
  }
}

/// A grey line with a small icon under a card ("System follows your
/// phone's setting.").
class HintLine extends StatelessWidget {
  const HintLine({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11.5, color: muted, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

/// The gold band across the top of a card ("Phone alerts are coming
/// before the pilot").
class SoonBand extends StatelessWidget {
  const SoonBand({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final ink = dark ? AppColors.darkPendingText : AppColors.pendingText;
    return ColoredBox(
      color: dark ? AppColors.darkPendingBg : AppColors.goldBg,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, size: 16, color: ink),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
