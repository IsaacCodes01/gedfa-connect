import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/flag_stripe.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/list_dropdowns.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';

/// The frame of Season stats (HT7): the header, the Gold rings behind
/// everything (Isaac's choice A), the dropdown and the two rows of pills.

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

/// "Overview ▾": the category.
class StatsDropdown extends StatelessWidget {
  const StatsDropdown({
    super.key,
    required this.category,
    required this.onChanged,
  });

  final StatCategory category;
  final ValueChanged<StatCategory> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scheme = Theme.of(context).colorScheme;
      final dark = Theme.of(context).brightness == Brightness.dark;
      final line = Size(box.maxWidth - 12, 42);
      return MenuAnchor(
        alignmentOffset: const Offset(0, 6),
        style: dropdownMenuStyle(context).copyWith(
          minimumSize: WidgetStatePropertyAll(Size(box.maxWidth, 0)),
          maximumSize: WidgetStatePropertyAll(
            Size(box.maxWidth, double.infinity),
          ),
        ),
        menuChildren: [
          for (final c in StatCategory.values)
            MenuItemButton(
              key: ValueKey('stat-${c.name}'),
              onPressed: () => onChanged(c),
              style: MenuItemButton.styleFrom(
                backgroundColor: c == category
                    ? (dark ? AppColors.darkNavPill : AppColors.navPill)
                    : null,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: line,
                maximumSize: Size(line.width, double.infinity),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              leadingIcon: StatIcon(
                c,
                color: c == StatCategory.assists || c == StatCategory.penalties
                    ? scheme.onSurface
                    : scheme.primary,
              ),
              trailingIcon: c == category
                  ? Icon(Icons.check_rounded, size: 20, color: scheme.primary)
                  : null,
              child: Text(
                c.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: c == category ? FontWeight.w600 : FontWeight.w500,
                  color: scheme.onSurface,
                ),
              ),
            ),
        ],
        builder: (context, menu, _) => Semantics(
          button: true,
          expanded: menu.isOpen,
          label: 'Category: ${category.label}. Change',
          excludeSemantics: true,
          child: Material(
            color: Colors.white.withValues(alpha: 0.12),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
            ),
            child: InkWell(
              key: const ValueKey('statDropdown'),
              onTap: () => menu.isOpen ? menu.close() : menu.open(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    StatIcon(category),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        category.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: menu.isOpen ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(
                        Icons.expand_more_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Division · U13 · U15 · U17, and All · League · Cup · Gala.
class StatsPills extends StatelessWidget {
  const StatsPills({
    super.key,
    required this.side,
    required this.comp,
    required this.onSide,
    required this.onComp,
  });

  final StatSide side;
  final StatComp comp;
  final ValueChanged<StatSide> onSide;
  final ValueChanged<StatComp> onComp;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final s in StatSide.values)
            _Pill(
              label: s.label,
              on: s == side,
              fill: AppColors.ghanaGold,
              ink: AppColors.onGold,
              onTap: () => onSide(s),
            ),
        ],
      ),
      const SizedBox(height: 11),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final c in StatComp.values)
            _Pill(
              label: c.label,
              icon: c == StatComp.all ? null : compIcon(c),
              small: true,
              on: c == comp,
              fill: Colors.white,
              ink: AppColors.heroDark,
              onTap: () => onComp(c),
            ),
        ],
      ),
    ],
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.on,
    required this.fill,
    required this.ink,
    required this.onTap,
    this.icon,
    this.small = false,
  });

  final String label;
  final bool on;
  final Color fill;
  final Color ink;
  final IconData? icon;
  final bool small;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = on ? ink : Colors.white;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? fill : Colors.white.withValues(alpha: 0.12),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: small ? 12 : 15,
              vertical: small ? 6 : 7.5,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: small ? 12 : 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
