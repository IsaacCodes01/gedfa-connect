import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/player_season.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';

/// Season stats (HT7) of one side and kind of match, live: approve a
/// report and the numbers move.
final seasonStatsProvider = Provider.autoDispose
    .family<AsyncValue<SeasonStats>, (StatSide, StatComp)>((ref, filter) {
      final fixtures = ref.watch(seasonFixturesProvider);
      final reports = ref.watch(matchStatsProvider);
      final cups = ref.watch(seasonCupsProvider);
      for (final a in <AsyncValue<Object?>>[fixtures, reports, cups]) {
        if (a.hasError) return AsyncError(a.error!, a.stackTrace!);
      }
      if (!fixtures.hasValue || !reports.hasValue || !cups.hasValue) {
        return const AsyncLoading();
      }
      return AsyncData(
        SeasonStats.of(
          fixtures: fixtures.value!,
          approved: reports.value!,
          cups: {for (final c in cups.value!) c.id: c},
          now: ref.watch(minuteProvider),
          side: filter.$1,
          comp: filter.$2,
        ),
      );
    });

/// One player's numbers for their profile, live like [seasonStatsProvider].
final playerSeasonProvider = Provider.autoDispose
    .family<AsyncValue<PlayerSeason>, String>(
      (ref, playerId) => ref
          .watch(matchStatsProvider)
          .whenData((reports) => PlayerSeason.of(playerId, reports)),
    );
