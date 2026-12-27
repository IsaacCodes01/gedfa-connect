import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/season_stats_provider.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// "This season" on a player's profile: Apps, Goals, Assists, Yellow and
/// Red, live from the reports the FA approved.
class PlayerSeasonCard extends ConsumerWidget {
  const PlayerSeasonCard({super.key, required this.playerId});

  final String playerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final async = ref.watch(playerSeasonProvider(playerId));
    final season = async.value;

    // Never zeros when the numbers couldn't be read
    if (season == null && async.hasError) {
      return TileGroup(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: LoadProblemLine(
              title: "Couldn't load this season",
              onRetry: () => ref.invalidate(matchStatsProvider),
            ),
          ),
        ],
      );
    }

    return TileGroup(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  for (final (label, number) in [
                    ('Apps', season?.apps),
                    ('Goals', season?.goals),
                    ('Assists', season?.assists),
                    ('Yellow', season?.yellow),
                    ('Red', season?.red),
                  ])
                    Expanded(
                      child: Semantics(
                        label: '$label: ${number ?? 'loading'}',
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            Text(
                              '${number ?? '–'}',
                              key: ValueKey('season-$label'),
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            // The gap keeps the words apart on a small phone
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  label,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: muted,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                season == null
                    ? 'Loading this season…'
                    : season.isEmpty
                    ? 'Nothing yet. The numbers come when GEDFA approves '
                          'a match report.'
                    : 'League and cups, from approved match reports.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
