import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/flag_stripe.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/list_dropdowns.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';

/// The frame of Season stats (HT7): the header, the Gold rings behind
/// everything (Isaac's choice A), the three dropdowns and the search
/// (Season Stats 2, mockup ss-season-stats-2.html).

IconData compIcon(StatComp c) => switch (c) {
  StatComp.all || StatComp.league => Icons.leaderboard_rounded,
  StatComp.cup => Icons.emoji_events_rounded,
  StatComp.gala => Icons.festival_rounded,
};

/// A category's picture: the timeline's own drawings where there is one.
class StatIcon extends StatelessWidget {
  const StatIcon(
    this.category, {
    super.key,
    this.size = 20,
    this.color = AppColors.ghanaGold,
  });

  final StatCategory category;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final glyph = switch (category) {
      StatCategory.overview || StatCategory.cleanSheets => null,
      StatCategory.goals ||
      StatCategory.headers ||
      StatCategory.freeKicks => MatchGlyph.goal,
      StatCategory.assists => MatchGlyph.assist,
      StatCategory.cards => MatchGlyph.secondYellow,
      StatCategory.yellow => MatchGlyph.yellow,
      StatCategory.red => MatchGlyph.red,
      StatCategory.penalties => MatchGlyph.penalty,
      StatCategory.ownGoals => MatchGlyph.ownGoal,
    };
    return glyph == null
        ? Icon(
            category == StatCategory.overview
                ? Icons.leaderboard_rounded
                : Icons.front_hand_rounded,
            size: size,
            color: color,
          )
        : MatchIcon(glyph, size: size, color: color);
  }
}

/// The FA Home's blue header, small, with ← (it stays while the page
/// scrolls).
class StatsHeader extends StatelessWidget {
  const StatsHeader({
    super.key,
    required this.title,
    required this.line,
    required this.fallback,
    this.action,
  });

  final String title;
  final String line;
  final String fallback;

  /// Right: Share (HT8).
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        clipBehavior: Clip.hardEdge,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppColors.heroGradient,
            stops: [0, 0.55, 1],
          ),
        ),
        child: CustomPaint(
          painter: const _HeaderRings(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              MediaQuery.paddingOf(context).top + 12,
              14,
              14,
            ),
            child: Row(
              children: [
                _glass(AppBackButton(fallback: fallback)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      Text(
                        line,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (action case final a?) ...[
                  const SizedBox(width: 12),
                  _glass(a),
                ],
              ],
            ),
          ),
        ),
      ),
      const FlagStripe(height: 4),
    ],
  );

  static Widget _glass(Widget button) => IconButtonTheme(
    data: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white.withValues(alpha: 0.4),
        backgroundColor: Colors.white.withValues(alpha: 0.14),
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
      ),
    ),
    child: button,
  );
}

class _HeaderRings extends CustomPainter {
  const _HeaderRings();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawCircle(
        Offset(size.width - 50, 40),
        96,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 28
          ..color = Colors.white.withValues(alpha: 0.06),
      )
      ..drawCircle(
        Offset(size.width - 120, size.height + 10),
        80,
        Paint()..color = AppColors.ghanaGold.withValues(alpha: 0.08),
      );
  }

  @override
  bool shouldRepaint(_HeaderRings old) => false;
}

/// Deep blue with the gold rings low on the right. They stay still while
/// the numbers scroll over them.
class StatsGround extends StatelessWidget {
  const StatsGround({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [AppColors.darkBackground, AppColors.darkHeroBlue]
              : const [AppColors.heroDark, AppColors.deepBlue],
        ),
      ),
      child: CustomPaint(
        painter: const _GoldRings(),
        // The buttons' ripples show on the blue
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

class _GoldRings extends CustomPainter {
  const _GoldRings();

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on 375 × 560 and made big enough to fill the page
    final scale = math.max(size.width / 375, size.height / 560);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate((size.width - 375 * scale) / 2, size.height - 560 * scale)
      ..scale(scale);
    void ring(Offset at, double radius, double width, Color color) =>
        canvas.drawCircle(
          at,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..color = color,
        );
    const low = Offset(345, 530);
    canvas.drawCircle(
      low,
      130,
      Paint()..color = AppColors.ghanaGold.withValues(alpha: 0.12),
    );
    ring(low, 185, 26, AppColors.ghanaGold.withValues(alpha: 0.10));
    ring(low, 250, 30, Colors.white.withValues(alpha: 0.045));
    ring(const Offset(10, 60), 110, 28, Colors.white.withValues(alpha: 0.045));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GoldRings old) => false;
}

/// One dropdown on the blue: the big one (Overview, Goals…) and the two
/// slim ones under it (Division…, All competitions…). A label that is too
/// long ends in "…".
class StatsDropdown<T> extends StatelessWidget {
  const StatsDropdown({
    super.key,
    required this.name,
    required this.value,
    required this.values,
    required this.label,
    required this.keyOf,
    required this.onChanged,
    this.shown,
    this.iconOf,
    this.menuExtra = 0,
    this.height = 42,
  });

  /// "Category", for a screen reader.
  final String name;
  final T value;
  final List<T> values;
  final String Function(T) label;

  /// The words on the closed button, when they say more than in the list.
  final String? shown;
  final String Function(T) keyOf;
  final ValueChanged<T> onChanged;

  /// With pictures it is the big one.
  final StatCategory Function(T)? iconOf;

  /// How much wider the list is than the button.
  final double menuExtra;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scheme = Theme.of(context).colorScheme;
      final dark = Theme.of(context).brightness == Brightness.dark;
      final big = iconOf != null;
      final width = box.maxWidth + menuExtra;
      final line = Size(width - 12, 44);
      final words = shown ?? label(value);
      return MenuAnchor(
        alignmentOffset: const Offset(0, 6),
        style: dropdownMenuStyle(context).copyWith(
          minimumSize: WidgetStatePropertyAll(Size(width, 0)),
          maximumSize: WidgetStatePropertyAll(Size(width, double.infinity)),
        ),
        menuChildren: [
          for (final v in values)
            MenuItemButton(
              key: ValueKey(keyOf(v)),
              onPressed: () => onChanged(v),
              style: MenuItemButton.styleFrom(
                backgroundColor: v == value
                    ? (dark ? AppColors.darkNavPill : AppColors.navPill)
                    : null,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: line,
                maximumSize: Size(line.width, double.infinity),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              leadingIcon: switch (iconOf?.call(v)) {
                null => null,
                final c => StatIcon(
                  c,
                  color:
                      c == StatCategory.assists || c == StatCategory.penalties
                      ? scheme.onSurface
                      : scheme.primary,
                ),
              },
              trailingIcon: v == value
                  ? Icon(Icons.check_rounded, size: 20, color: scheme.primary)
                  : null,
              child: Text(
                label(v),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: v == value ? FontWeight.w600 : FontWeight.w500,
                  color: v == value ? scheme.primary : scheme.onSurface,
                ),
              ),
            ),
        ],
        builder: (context, menu, _) => Semantics(
          button: true,
          expanded: menu.isOpen,
          label: '$name: $words. Change',
          excludeSemantics: true,
          onTap: menu.open,
          child: _GlassBox(
            radius: big ? 15 : 13,
            onTap: () => menu.isOpen ? menu.close() : menu.open(),
            child: Container(
              constraints: BoxConstraints(minHeight: height),
              padding: const EdgeInsets.fromLTRB(13, 4, 9, 4),
              child: Row(
                children: [
                  if (iconOf case final icon?) ...[
                    StatIcon(icon(value)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      words,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: big ? 15.5 : 13.5,
                        fontWeight: big ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: menu.isOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.expand_more_rounded,
                      size: 21,
                      color: AppColors.onNavySoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Glass on the blue that can be tapped.
class _GlassBox extends StatelessWidget {
  const _GlassBox({
    required this.radius,
    required this.onTap,
    required this.child,
  });

  final double radius;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.12),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: Colors.white.withValues(alpha: 0.24)),
    ),
    child: InkWell(onTap: onTap, child: child),
  );
}

/// The 🔍 beside the big dropdown.
class StatsSearchButton extends StatelessWidget {
  const StatsSearchButton({super.key, required this.onTap});

  /// As high as the big dropdown.
  static const size = 46.0;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      StatsGlassButton(tip: 'Search', icon: Icons.search_rounded, onTap: onTap);
}

/// A square button on the blue.
class StatsGlassButton extends StatelessWidget {
  const StatsGlassButton({
    super.key,
    required this.tip,
    required this.icon,
    required this.onTap,
  });

  final String tip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tip,
    child: Semantics(
      button: true,
      child: SizedBox.square(
        dimension: StatsSearchButton.size,
        child: _GlassBox(
          radius: 15,
          onTap: onTap,
          child: Icon(icon, color: Colors.white),
        ),
      ),
    ),
  );
}

/// The open search: a white field with a gold edge that grows out of the
/// 🔍. ✕ clears it and closes it.
class StatsSearchField extends StatelessWidget {
  const StatsSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onClose,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.14, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280),
    curve: Curves.easeOut,
    builder: (context, open, child) =>
        ClipRect(clipper: _FromRight(open), child: child),
    child: Container(
      constraints: const BoxConstraints(minHeight: StatsSearchButton.size),
      padding: const EdgeInsets.only(left: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.ghanaGold, width: 2.5),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 22, color: AppColors.heroDark),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              key: const ValueKey('statSearch'),
              controller: controller,
              autofocus: true,
              onChanged: (_) => onChanged(),
              textInputAction: TextInputAction.search,
              cursorColor: AppColors.deepBlue,
              style: const TextStyle(color: AppColors.heroDark, fontSize: 15),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: hint,
                hintStyle: TextStyle(
                  color: AppColors.heroDark.withValues(alpha: 0.65),
                  fontSize: 15,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Close search',
            // The field stays as high as the dropdown it replaces
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            constraints: const BoxConstraints.tightFor(width: 41, height: 41),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.close_rounded, size: 21),
            color: AppColors.heroDark,
            onPressed: onClose,
          ),
        ],
      ),
    ),
  );
}

class _FromRight extends CustomClipper<Rect> {
  const _FromRight(this.open);

  final double open;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(size.width * (1 - open), 0, size.width, size.height);

  @override
  bool shouldReclip(_FromRight old) => old.open != open;
}

/// Nothing to count: the picture, a short title and why.
class NoStatsYet extends StatelessWidget {
  const NoStatsYet({
    super.key,
    this.icon,
    this.category,
    this.title = 'None yet',
    required this.line,
  });

  final IconData? icon;
  final StatCategory? category;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 50),
    child: Column(
      children: [
        if (category case final c?)
          StatIcon(c, size: 44)
        else
          Icon(icon, size: 44, color: AppColors.ghanaGold),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          line,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 13.5),
        ),
      ],
    ),
  );
}
