import 'package:flutter/material.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart'
    show softButtonStyle;

/// 4d2: a gentle reminder on the team's Home until the club has said what
/// its ground has. "Not now" hides it for 7 days.
class HomeGroundReminder extends StatelessWidget {
  const HomeGroundReminder({
    super.key,
    required this.onAdd,
    required this.onLater,
  });

  final VoidCallback onAdd;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: DashboardCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on_outlined, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Add your home ground details for match-day checks',
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'You can do it any time.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: softButtonStyle(context),
              onPressed: onAdd,
              child: const Text('Add them'),
            ),
            TextButton(onPressed: onLater, child: const Text('Not now')),
          ],
        ),
      ),
    );
  }
}
