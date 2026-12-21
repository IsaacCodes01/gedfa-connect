import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/screening/domain/screening_day.dart';
import 'package:gedfa_connect/features/screening/presentation/widgets/date_block.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';

/// Board J1: the screening day on the team's Squad tab (Juvenile side;
/// the MT-i strip). One card per coming screening day; each one goes away
/// the day after. Nothing shows when no day is set.
class ScreeningCards extends ConsumerWidget {
  const ScreeningCards({super.key, required this.waiting});

  /// This team's children waiting for screening, per age group
  final Map<AgeGroup, int> waiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final days = [
      for (final day in ref.watch(upcomingScreeningsProvider).value ?? const [])
        if (day.isShownOn(now)) day,
    ];
    if (days.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in days) ...[
          _Card(day: day, waiting: waiting),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// One screening day (MT-i, mockup MT5): the calendar block, "Screening
/// day", the time, the place and what to bring, and a gold "2 waiting"
/// when this club has children waiting for that day.
class _Card extends StatelessWidget {
  const _Card({required this.day, required this.waiting});

  final ScreeningDay day;
  final Map<AgeGroup, int> waiting;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mine = day.groups.fold(0, (sum, g) => sum + (waiting[g] ?? 0));
    // "Bring: …" only when the FA typed something
    final bring = day.note.isEmpty ? '' : ' · Bring: ${day.note}';

    return Semantics(
      container: true,
      child: EdgeCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            DateBlock(day: day.startsAt.toLocal(), compact: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Screening day',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${day.timeText} · ${day.venue}$bring',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (mine > 0) ...[
              const SizedBox(width: 8),
              TonePill('$mine waiting', PillTone.gold),
            ],
          ],
        ),
      ),
    );
  }
}
