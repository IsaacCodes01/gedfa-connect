import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/screening/presentation/widgets/date_block.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';

/// The next screening day on the FA's Players › Juvenile (board J5; new
/// look MT-c, mockup MT3): a small card with the calendar block, "Next
/// screening", the time, the place and the age groups, and ›. With no day
/// set: "No screening day set yet", "Add a day". Both open More › Juvenile
/// screening.
class NextScreeningStrip extends ConsumerWidget {
  const NextScreeningStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final daysAsync = ref.watch(upcomingScreeningsProvider);
    if (!daysAsync.hasValue) return const SizedBox.shrink();
    final next = daysAsync.requireValue.firstOrNull;
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);

    return EdgeCard(
      onTap: () => context.open(Routes.adminScreening),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          if (next == null)
            const ColourSquare(
              icon: Icons.event_rounded,
              color: AppColors.tileViolet,
              size: 44,
              glow: false,
            )
          else
            DateBlock(day: next.startsAt.toLocal(), compact: true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  next == null ? 'No screening day set yet' : 'Next screening',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                if (next == null)
                  Text('Add a day', style: muted)
                else
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('${next.timeText} · ${next.venue} ·', style: muted),
                      for (final group in next.groups)
                        TonePill(group.label, PillTone.violet),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
