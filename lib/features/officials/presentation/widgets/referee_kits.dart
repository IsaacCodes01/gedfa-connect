import 'package:flutter/material.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/kit_preview.dart';

/// S11c (Isaac, 23 Dec 2026, mockup S11c): the referee colours drawn as
/// small referee kits instead of square boxes. Kits are 28 px wide on
/// Match details and 22 px on the Home card (beside the words).

/// How wide a referee kit is on Match details (Isaac chose 28).
const refereeKitWidth = 28.0;

/// How wide the kits are on the referee's Home card, beside the words.
const homeKitWidth = 22.0;

/// One referee colour as a kit: shirt in the colour, black shorts.
class RefereeKit extends StatelessWidget {
  const RefereeKit({
    super.key,
    required this.name,
    required this.colour,
    this.width = refereeKitWidth,
  });

  final String name;
  final Color colour;
  final double width;

  @override
  Widget build(BuildContext context) => KitPreview(
    kit: refereeKit(colour),
    width: width,
    socks: false,
    semanticLabel: '$name referee kit',
  );
}

/// Match details › Officials: "Referee colour for this match:", then every
/// colour that fits as a kit with its name under it, "or" between them.
class RefereeKitsLine extends StatelessWidget {
  const RefereeKitsLine({super.key, required this.colours});

  final List<(String, Color)> colours;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Referee colour for this match:',
          style: text.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final (i, (name, colour)) in colours.indexed) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RefereeKit(name: name, colour: colour),
                    const SizedBox(height: 2),
                    Text(
                      name,
                      style: text.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (i < colours.length - 1)
                Padding(
                  // level with the kits, not with their names
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    'or',
                    style: text.bodySmall?.copyWith(color: muted),
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A team's kit on the referee's Home card: a small drawn kit (shirt and
/// shorts), or, for a kit made from photos, a small picture of its shirt.
class SmallTeamKit extends StatelessWidget {
  const SmallTeamKit({super.key, required this.kit});

  final Kit kit;

  @override
  Widget build(BuildContext context) {
    final shirt = kit.photos?.shirt.url;
    if (!kit.isPhotos) {
      return KitPreview(kit: kit, width: homeKitWidth, socks: false);
    }
    return Container(
      width: homeKitWidth,
      height: homeKitWidth,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: shirt == null || shirt.isEmpty
          ? null
          : Image.network(
              shirt,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
    );
  }
}
