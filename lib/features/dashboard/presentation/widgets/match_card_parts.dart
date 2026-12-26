import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/open_link.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/referee_kits.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';

// The pieces the referee's Home (HT2) and the team's Home (HT4) share.

/// How wide the big kits are.
const bigKitWidth = 42.0;

/// Two buttons side by side, or one.
class CardButtons extends StatelessWidget {
  const CardButtons(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: child),
        ],
      ],
    ),
  );
}

ButtonStyle smallButton(BuildContext context) => FilledButton.styleFrom(
  minimumSize: const Size(0, 36),
  padding: const EdgeInsets.symmetric(horizontal: 12),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
);

class DirectionsButton extends StatelessWidget {
  const DirectionsButton({super.key, required this.venue});

  final String venue;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    style: smallButton(context),
    onPressed: () => openLink(directionsLink(venue)),
    icon: const Icon(Icons.directions_rounded, size: 18),
    label: const Text(
      'Directions',
      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
    ),
  );
}

/// Both crests with something between them: the kick-off, or the score.
class MatchVersus extends StatelessWidget {
  const MatchVersus({
    super.key,
    required this.fixture,
    required this.big,
    required this.small,
    this.mini = false,
  });

  final Fixture fixture;
  final String big;
  final String small;

  /// Smaller crests with the short names (the cards of match day).
  final bool mini;

  @override
  Widget build(BuildContext context) {
    Widget side(FixtureSide s) => Expanded(
      child: Column(
        children: [
          FixtureCrest(side: s, size: mini ? 40 : 50),
          const SizedBox(height: 5),
          Text(
            mini ? s.shortName : s.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(0, mini ? 4 : 12, 0, mini ? 0 : 10),
      child: Row(
        // From the top: the crests stay level when one name takes two lines
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          side(fixture.home),
          const SizedBox(width: 6),
          Column(
            children: [
              SizedBox(height: mini ? 9 : 14),
              Text(
                big,
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                small,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
          side(fixture.away),
        ],
      ),
    );
  }
}

/// Where a match stands, on one card: the crests with the time or score,
/// a coloured box that says what it is, and the button for it.
class MatchStateCard extends StatelessWidget {
  const MatchStateCard({
    super.key,
    required this.fixture,
    required this.big,
    required this.small,
    required this.icon,
    required this.tone,
    required this.title,
    required this.detail,
    this.button,
    this.second,
    this.extra,
  });

  final Fixture fixture;
  final String big;
  final String small;
  final IconData icon;
  final AccentTone tone;
  final String title;
  final String detail;
  final Widget? button;

  /// A second, quieter button beside it (a team's "Change", HT4).
  final Widget? second;

  /// Between the box and the buttons (a team's kits, HT4).
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MatchVersus(fixture: fixture, big: big, small: small, mini: true),
          StateStrip(icon: icon, tone: tone, title: title, detail: detail),
          ?extra,
          if (button != null || second != null) CardButtons([?button, ?second]),
        ],
      ),
    );
  }
}

/// A coloured box in a card: an icon, a title, a line, maybe a button.
class StateStrip extends StatelessWidget {
  const StateStrip({
    super.key,
    required this.icon,
    required this.tone,
    required this.title,
    required this.detail,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final AccentTone tone;
  final String title;
  final String detail;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: tone.background(dark),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(icon, color: tone.foreground(dark)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (detail.isNotEmpty)
                        Text(
                          detail,
                          style: const TextStyle(fontSize: 12, height: 1.35),
                        ),
                    ],
                  ),
                ),
                if (trailing case final t?) ...[const SizedBox(width: 10), t],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two kits side by side with a thin line between them (HT4): the two teams
/// of a match, or our outfield kit and our goalkeeper's.
class KitPair extends StatelessWidget {
  const KitPair({
    super.key,
    required this.left,
    required this.right,
    this.width = 48,
    this.lines = false,
  });

  final ({Kit kit, String words, bool ours}) left;
  final ({Kit kit, String words, bool ours}) right;
  final double width;

  /// A line above and under.
  final bool lines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final line = BorderSide(color: dashboardBorder(context));

    Widget place(({Kit kit, String words, bool ours}) k) => Expanded(
      child: Column(
        children: [
          SizedBox(
            height: 52,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SmallTeamKit(kit: k.kit, width: width),
            ),
          ),
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              k.words,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: k.ours ? 12 : 11.5,
                height: 1.3,
                fontWeight: k.ours ? FontWeight.w600 : FontWeight.w400,
                color: k.ours ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.only(top: 11, bottom: 9),
      decoration: BoxDecoration(
        border: lines ? Border(top: line, bottom: line) : null,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            place(left),
            VerticalDivider(width: 1, color: line.color),
            place(right),
          ],
        ),
      ),
    );
  }
}

/// A small shirt and shorts with the player's number on the chest (Isaac,
/// 26 Dec 2026). The number always fits the shirt: it shrinks before it
/// touches the edges, whatever the phone's text size.
class NumberedShirt extends StatelessWidget {
  const NumberedShirt({
    super.key,
    required this.kit,
    required this.number,
    required this.width,
  });

  final Kit kit;
  final int? number;
  final double width;

  @override
  Widget build(BuildContext context) {
    // Black on a light shirt, white on a dark one. A pattern or a photo
    // has more than one colour, so the number gets a thin edge there
    final light = !kit.isPhotos && kit.primary.computeLuminance() > 0.4;
    final ink = light ? AppColors.ink : Colors.white;
    final edge = light ? Colors.white : AppColors.ink;
    final busy = kit.isPhotos || kit.needsSecondary;
    // The chest on the kit's own grid (100 x 102): below the collar, above
    // the hem, inside the sleeves. A photo is the whole square
    final chest = kit.isPhotos
        ? Rect.fromLTWH(width * .2, width * .28, width * .6, width * .48)
        : Rect.fromLTWH(width * .23, width * .19, width * .54, width * .46);
    return Stack(
      children: [
        SmallTeamKit(kit: kit, width: width),
        if (number case final n?)
          Positioned.fromRect(
            rect: chest,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$n',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: width * .4,
                  height: 1,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w700,
                  color: ink,
                  shadows: [
                    if (busy)
                      for (final o in const [
                        Offset(.7, 0),
                        Offset(-.7, 0),
                        Offset(0, .7),
                        Offset(0, -.7),
                      ])
                        Shadow(color: edge, offset: o),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
