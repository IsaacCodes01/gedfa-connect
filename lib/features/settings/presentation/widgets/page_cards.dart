import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/pitch_lines_painter.dart';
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

// MS-c (mockup S7, Isaac 21 Dec 2026): the pieces of the FA's More pages
// (Announcements, Season fees, People and roles, League settings, Juvenile
// screening).

/// The navy card on top of a page: a small label, a big number and three
/// glass boxes under it ("This season / 3 sent · last 2 days ago").
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    super.key,
    required this.label,
    required this.big,
    this.small,
    this.ring,
    this.pill,
    this.facts = const [],
    this.colors,
    this.darkColors,
  });

  final String label;
  final String big;

  /// Smaller words after [big] (" of 5,000").
  final String? small;

  /// Left of the words (Season fees: the ring).
  final Widget? ring;

  /// Under the number (Season fees: "2 payments to confirm").
  final Widget? pill;

  /// The glass boxes: (number, word).
  final List<(String, String)> facts;

  /// Another gradient (Juvenile screening: violet).
  final List<Color>? colors;
  final List<Color>? darkColors;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            text: big,
            children: [
              if (small != null)
                TextSpan(
                  text: ' $small',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
                    letterSpacing: 0,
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
        if (pill != null) ...[const SizedBox(height: 6), pill!],
      ],
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? (darkColors ?? AppColors.darkHeroGradient)
              : (colors ?? AppColors.heroGradient),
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
                if (ring == null)
                  words
                else
                  Row(
                    children: [
                      ring!,
                      const SizedBox(width: 14),
                      Expanded(child: words),
                    ],
                  ),
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var i = 0; i < facts.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: _GlassFact(facts[i])),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassFact extends StatelessWidget {
  const _GlassFact(this.fact);

  final (String, String) fact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.glassWhite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              fact.$1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            fact.$2,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

/// The 86 px ring on a [SummaryCard] ("60% collected").
class SummaryRing extends StatelessWidget {
  const SummaryRing({
    super.key,
    required this.progress,
    required this.word,
    required this.semanticsLabel,
  });

  final double progress;
  final String word;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).round();
    return SizedBox(
      width: 86,
      height: 86,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 10,
              color: AppColors.ghanaGold,
              backgroundColor: AppColors.glassWhite,
              semanticsLabel: semanticsLabel,
              semanticsValue: '$percent%',
            ),
          ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.85),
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
                Text(
                  word,
                  style: const TextStyle(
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
    );
  }
}

/// A gold pill on a [SummaryCard] ("2 payments to confirm").
class GoldPill extends StatelessWidget {
  const GoldPill(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.ghanaGold,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// One choice of [FilterPills].
class FilterPill<T> {
  const FilterPill(this.value, this.label, [this.count]);

  final T value;
  final String label;
  final int? count;
}

/// Pill filters with counts ("All 5 · Owing 3 · Paid 2"): the chosen one is
/// navy (gold in dark mode).
class FilterPills<T> extends StatelessWidget {
  const FilterPills({
    super.key,
    required this.pills,
    required this.selected,
    required this.onChanged,
  });

  final List<FilterPill<T>> pills;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final pill in pills)
          _FilterChoice(
            label: pill.label,
            count: pill.count,
            on: pill.value == selected,
            onTap: () => onChanged(pill.value),
            onColour: dark ? AppColors.ghanaGold : AppColors.navy,
            onInk: dark ? AppColors.navy : Colors.white,
            offColour: scheme.surface,
            offInk: scheme.onSurface,
            line: dark ? AppColors.darkCardBorder : AppColors.cardBorder,
            bubble: Theme.of(context).scaffoldBackgroundColor,
          ),
      ],
    );
  }
}

class _FilterChoice extends StatelessWidget {
  const _FilterChoice({
    required this.label,
    required this.count,
    required this.on,
    required this.onTap,
    required this.onColour,
    required this.onInk,
    required this.offColour,
    required this.offInk,
    required this.line,
    required this.bubble,
  });

  final String label;
  final int? count;
  final bool on;
  final VoidCallback onTap;
  final Color onColour;
  final Color onInk;
  final Color offColour;
  final Color offInk;
  final Color line;
  final Color bubble;

  @override
  Widget build(BuildContext context) {
    final ink = on ? onInk : offInk;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? onColour : offColour,
        shape: StadiumBorder(side: BorderSide(color: on ? onColour : line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 5),
                  Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: on ? onInk.withValues(alpha: 0.2) : bubble,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '$count',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The solid blue button floating at the bottom ("New announcement").
class PageFab extends StatelessWidget {
  const PageFab({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: onPressed,
      backgroundColor: AppColors.deepBlue,
      foregroundColor: Colors.white,
      elevation: 6,
      shape: const StadiumBorder(),
      icon: Icon(icon, size: 20),
      label: Text(
        label,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// The colours a [TonePill] can have.
enum PillTone { blue, red, gold, green, teal, grey, violet }

/// A small coloured tag ("Important", "Pinned", "Chairman", "Referee").
class TonePill extends StatelessWidget {
  const TonePill(this.label, this.tone, {super.key, this.dot = false});

  final String label;
  final PillTone tone;

  /// A small dot before the word ("● Open"), drawn (the fonts have no ●).
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final (bg, ink) = switch (tone) {
      PillTone.blue =>
        dark
            ? (AppColors.darkNavPill, AppColors.darkLink)
            : (AppColors.navPill, AppColors.deepBlue),
      PillTone.red =>
        dark
            ? (AppColors.darkRejectedBg, AppColors.darkRejectedText)
            : (AppColors.rejectedBg, AppColors.rejectedText),
      PillTone.gold =>
        dark
            ? (AppColors.darkPendingBg, AppColors.darkPendingText)
            : (AppColors.goldBg, AppColors.pendingText),
      PillTone.green =>
        dark
            ? (AppColors.darkApprovedBg, AppColors.darkApprovedText)
            : (AppColors.approvedBg, AppColors.approvedText),
      PillTone.teal =>
        dark
            ? (AppColors.darkTealBg, AppColors.darkTealInk)
            : (AppColors.tealBg, AppColors.tileTeal),
      PillTone.grey =>
        dark
            ? (AppColors.darkTrack, AppColors.darkMuted)
            : (AppColors.track, AppColors.muted),
      PillTone.violet =>
        dark
            ? (AppColors.darkVioletBg, AppColors.darkVioletInk)
            : (AppColors.violetBg, AppColors.violetInk),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}
