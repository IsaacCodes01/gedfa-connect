import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/pitch_lines_painter.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

// SO-c (mockup S4b, profile P1, Isaac 20 Dec 2026): the More screen's
// building blocks. The screen itself (`more_screen.dart`) puts them
// together for the team admin, the FA admin and the referee.

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// [color] at [alpha] (0–1), for the soft tints.
Color _tint(Color color, double alpha) => color.withValues(alpha: alpha);

// ── Profile (P1 banner) ──────────────────────────────────────────────────

/// The top of More: a blue banner with faint pitch lines and a curved
/// bottom, the avatar over its edge (white and gold rings, a gold pencil),
/// the name, email and chips. Tap = My profile.
class ProfileBanner extends StatelessWidget {
  const ProfileBanner({
    super.key,
    required this.name,
    required this.email,
    required this.roleLabel,
    required this.club,
    required this.onTap,
  }) : compact = false,
       avatar = null;

  /// My profile's top (MS-a): a shorter banner, an 80 px avatar with no
  /// pencil, no email (it is in the Sign-in card), and no tap.
  const ProfileBanner.compact({
    super.key,
    required this.name,
    required this.roleLabel,
    required this.club,
    this.avatar,
  }) : email = '',
       onTap = null,
       compact = true;

  final String name;
  final String email;

  /// "TEAM ADMIN", "FA ADMIN", "REFEREE"
  final String roleLabel;

  /// The chip beside the role: the club (crest + name), or the district.
  final Widget club;
  final VoidCallback? onTap;
  final bool compact;

  /// In place of the initials (Team profile: the club's crest), inside the
  /// same white and gold rings.
  final Widget? avatar;

  static const bannerHeight = 104.0;
  static const avatarSize = 86.0;
  static const compactBannerHeight = 84.0;
  static const compactAvatarSize = 80.0;

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).scaffoldBackgroundColor;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final banner = compact ? compactBannerHeight : bannerHeight;
    final circle = compact ? compactAvatarSize : avatarSize;
    // How far the avatar rises over the banner
    final overlap = compact ? 56.0 : 64.0;

    final content = Column(
      children: [
        SizedBox(
          height: banner + circle - overlap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: banner,
                child: _Banner(page: page),
              ),
              Positioned(
                top: banner - overlap,
                left: 0,
                right: 0,
                child: Center(
                  child: _BigAvatar(
                    name: name,
                    page: page,
                    size: circle,
                    pencil: !compact,
                    child: avatar,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
        if (email.isNotEmpty)
          Text(
            email,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: muted),
          ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            _RoleChip(label: roleLabel),
            club,
          ],
        ),
      ],
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: 'My profile',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.page});

  final Color page;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? AppColors.darkHeroGradient
                    : const [
                        AppColors.deepBlue,
                        AppColors.deepBlue,
                        AppColors.brandBlue,
                      ],
              ),
            ),
          ),
          const CustomPaint(painter: PitchLinesPainter()),
          // The curved bottom, in the page's colour
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 27,
            child: LayoutBuilder(
              builder: (context, box) => DecoratedBox(
                decoration: BoxDecoration(
                  color: page,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.elliptical(box.maxWidth / 2, 26),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BigAvatar extends StatelessWidget {
  const _BigAvatar({
    required this.name,
    required this.page,
    required this.size,
    required this.pencil,
    this.child,
  });

  final String name;
  final Color page;
  final double size;
  final bool pencil;

  /// Drawn in place of the initials (a crest).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.deepBlue, AppColors.navy],
              ),
              boxShadow: [
                const BoxShadow(
                  color: AppColors.softShadow,
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
                const BoxShadow(color: AppColors.ghanaGold, spreadRadius: 7),
                BoxShadow(color: page, spreadRadius: 4),
              ],
            ),
            child:
                child ??
                Text(
                  initialsFor(name),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: size * 0.33,
                    fontWeight: FontWeight.w700,
                  ),
                ),
          ),
          // The pencil: tap anywhere on the profile to change it
          if (pencil)
            Positioned(
              right: -2,
              bottom: 2,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: AppColors.ghanaGold,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: page, spreadRadius: 3)],
                ),
                child: const Icon(
                  Icons.edit_rounded,
                  size: 15,
                  color: AppColors.navy,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkPendingBg : AppColors.goldBg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: dark ? AppColors.ghanaGold : AppColors.pendingText,
        ),
      ),
    );
  }
}

/// The chip beside the role: a small crest (or icon) and a name.
class ClubChip extends StatelessWidget {
  const ClubChip({super.key, required this.label, required this.leading});

  final String label;
  final Widget leading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(2, 2, 10, 2),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: _isDark(context)
              ? AppColors.darkCardBorder
              : AppColors.cardBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 20, height: 20, child: Center(child: leading)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three small facts in a card under the profile, e.g. 24 players ·
/// Division · Sat 9 Jan.
class ProfileFacts extends StatelessWidget {
  const ProfileFacts({super.key, required this.facts});

  /// (value, label) pairs; three of them.
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final line = _isDark(context)
        ? AppColors.darkCardBorder
        : AppColors.cardBorder;
    return Card(
      margin: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < facts.length; i++) ...[
              if (i > 0) VerticalDivider(width: 1, thickness: 1, color: line),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 4,
                  ),
                  child: Column(
                    children: [
                      Text(
                        facts[i].$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        facts[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, color: muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Shortcut tiles (the 2 × 2 grid) ─────────────────────────────────────

/// A solid coloured square with a white icon (C's icons).
class ColourSquare extends StatelessWidget {
  const ColourSquare({
    super.key,
    required this.icon,
    required this.color,
    this.size = 38,
    this.glow = true,
  });

  final IconData icon;
  final Color color;
  final double size;

  /// A soft shadow in its own colour (the tiles); none on the rows.
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: _tint(color, 0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: AppIcon(icon, color: Colors.white, size: size * 0.53),
    );
  }
}

/// One of the four big tiles: a coloured square, an ↗ (or [corner]), the
/// name, and something useful at the bottom ([child]). A soft tint of its
/// colour at the top, a faint big icon in the corner; it springs a little
/// when pressed.
class ShortcutTile extends StatefulWidget {
  const ShortcutTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.child,
    required this.onTap,
    this.corner,
  });

  final IconData icon;
  final Color color;
  final String title;
  final Widget child;
  final VoidCallback onTap;

  /// In place of the ↗ (Season fee: its ring).
  final Widget? corner;

  @override
  State<ShortcutTile> createState() => _ShortcutTileState();
}

class _ShortcutTileState extends State<ShortcutTile> {
  bool _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final scheme = Theme.of(context).colorScheme;
    final noMotion = MediaQuery.disableAnimationsOf(context);

    return AnimatedScale(
      scale: _down ? 0.95 : 1,
      duration: noMotion ? Duration.zero : const Duration(milliseconds: 150),
      curve: Curves.easeOutBack,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: dark ? AppColors.darkCardBorder : AppColors.cardBorder,
            ),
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
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.58],
              colors: [
                Color.alphaBlend(
                  _tint(widget.color, dark ? 0.22 : 0.10),
                  scheme.surface,
                ),
                scheme.surface,
              ],
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: widget.onTap,
            onTapDown: (_) => _press(true),
            onTapUp: (_) => _press(false),
            onTapCancel: () => _press(false),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 152),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    Positioned(
                      right: -12,
                      bottom: -14,
                      child: AppIcon(
                        widget.icon,
                        size: 72,
                        color: _tint(widget.color, 0.07),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ColourSquare(
                                icon: widget.icon,
                                color: widget.color,
                              ),
                              const Spacer(),
                              widget.corner ?? const _GoArrow(),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            widget.title,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 8),
                          DefaultTextStyle.merge(
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                            child: widget.child,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoArrow extends StatelessWidget {
  const _GoArrow();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.arrow_outward_rounded,
        size: 15,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Two tiles side by side, the same height.
class TilePair extends StatelessWidget {
  const TilePair({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      ),
    );
  }
}

/// The paid ring on the Season fee tile ("60%").
class FeeRing extends StatelessWidget {
  const FeeRing({super.key, required this.progress});

  /// 0–1
  final double progress;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 5,
              strokeCap: StrokeCap.round,
              color: dark ? AppColors.darkGreen : AppColors.greenInk,
              backgroundColor: dark ? AppColors.darkTrack : AppColors.track,
            ),
          ),
          Text(
            '${(progress * 100).round()}%',
            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// A small pill inside a tile ("Data saver off", "Coming soon").
class MiniPill extends StatelessWidget {
  const MiniPill(
    this.label, {
    super.key,
    this.icon,
    this.background,
    this.foreground,
  });

  final String label;
  final IconData? icon;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background ?? Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: fg),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A thin bar ("9 of 14 teams fully paid").
class ThinBar extends StatelessWidget {
  const ThinBar({super.key, required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: LinearProgressIndicator(
        value: progress,
        minHeight: 5,
        color: color,
        backgroundColor: _isDark(context)
            ? AppColors.darkTrack
            : AppColors.track,
      ),
    );
  }
}

/// Small overlapping faces with initials, then "+N".
class Faces extends StatelessWidget {
  const Faces({super.key, required this.names, required this.more});

  final List<String> names;
  final int more;

  static const _colours = [
    AppColors.deepBlue,
    AppColors.tileTeal,
    AppColors.tileViolet,
  ];

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final faces = [
      for (var i = 0; i < names.length; i++)
        (initialsFor(names[i]), _colours[i % _colours.length]),
      if (more > 0) ('+$more', AppColors.tileGrey),
    ];
    return SizedBox(
      height: 22,
      child: Stack(
        children: [
          for (var i = 0; i < faces.length; i++)
            Positioned(
              left: i * 16.0,
              child: Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: faces[i].$2,
                  shape: BoxShape.circle,
                  border: Border.all(color: surface, width: 2),
                ),
                child: Text(
                  faces[i].$1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          SizedBox(width: faces.length * 16.0 + 6),
        ],
      ),
    );
  }
}

// ── Rows ─────────────────────────────────────────────────────────────────

/// A compact row with a solid coloured square (C's rows).
class MoreRow extends StatelessWidget {
  const MoreRow({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            ColourSquare(icon: icon, color: color, size: 34, glow: false),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, size: 20, color: muted),
          ],
        ),
      ),
    );
  }
}

// ── Log out and the footer ───────────────────────────────────────────────

/// A soft red button (it still asks "Log out?" first).
class SoftLogOutButton extends StatelessWidget {
  const SoftLogOutButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = _isDark(context);
    final ink = dark ? AppColors.darkError : AppColors.error;
    return Material(
      color: dark ? AppColors.darkRejectedBg : AppColors.rejectedBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: SizedBox(
          height: 50,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded, color: ink, size: 20),
              const SizedBox(width: 8),
              Text(
                'Log out',
                style: TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The GEDFA logo (faint), the version and the season.
class MoreFooter extends StatelessWidget {
  const MoreFooter({super.key, required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      children: [
        Opacity(
          opacity: 0.5,
          child: Image.asset(
            'assets/images/gedfa_logo.png',
            width: 90,
            // Its letters are white: draw the whole logo in one soft colour
            color: muted,
            colorBlendMode: BlendMode.srcIn,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          line,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: muted),
        ),
      ],
    );
  }
}

/// Fades and lifts [child] in when the tab opens, [index] steps after the
/// first (the mockup's staggered entrance). None with less motion.
class EnterUp extends StatelessWidget {
  const EnterUp({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delay = 60 * index;
    final total = 450 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
