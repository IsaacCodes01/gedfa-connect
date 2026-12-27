import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ground.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/stats_ranking.dart';

/// "My team" on Season stats (Season Stats 2, D): a club's own numbers,
/// then its players. A tap on the ball, boot, hand or card sorts them.
class MyTeamStats extends StatelessWidget {
  const MyTeamStats({
    super.key,
    required this.team,
    required this.photos,
    required this.by,
    required this.onSort,
    required this.onShare,
    required this.wide,
  });

  final TeamSeason team;
  final Map<String, String?> photos;
  final StatCategory by;
  final ValueChanged<StatCategory> onSort;
  final VoidCallback onShare;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final totals = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            StatCrest(team.side, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    team.side.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  Text(
                    team.record,
                    style: const TextStyle(
                      color: AppColors.onNavySoft,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            StatsGlassButton(
              tip: 'Share a picture',
              icon: Icons.share_rounded,
              onTap: onShare,
            ),
          ],
        ),
        const SizedBox(height: 12),
        _boxes(context),
      ],
    );
    final players = _Players(
      players: team.players(by),
      photos: photos,
      by: by,
      onSort: onSort,
      photo: wide ? 38 : 34,
    );
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: totals),
              const SizedBox(width: 44),
              Expanded(child: players),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [totals, const SizedBox(height: 16), players],
          );
  }

  Widget _boxes(BuildContext context) {
    final boxes = <(String, String, Color?)>[
      ('${team.total(StatCategory.goals)}', 'Goals', AppColors.ghanaGold),
      ('${team.conceded}', 'Conceded', null),
      ('${team.total(StatCategory.assists)}', 'Assists', AppColors.ghanaGold),
      (
        '${team.total(StatCategory.cleanSheets)}',
        'Clean sheets',
        AppColors.greenGlow,
      ),
      (
        '${team.total(StatCategory.yellow)}',
        'Yellow cards',
        AppColors.ghanaGold,
      ),
      ('${team.total(StatCategory.red)}', 'Red cards', AppColors.redGlow),
      (team.penalties, 'Penalties', null),
      ('${team.total(StatCategory.ownGoals)}', 'Own goals', null),
    ];
    return LayoutBuilder(
      builder: (context, size) {
        // A very small phone or large text: two beside each other
        final many =
            size.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 300
            ? 2
            : 4;
        return Column(
          children: [
            for (var i = 0; i < boxes.length; i += many) ...[
              if (i > 0) const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (j, b) in boxes.skip(i).take(many).indexed) ...[
                      if (j > 0) const SizedBox(width: 8),
                      Expanded(child: _Box(b.$1, b.$2, b.$3)),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Box extends StatelessWidget {
  const _Box(this.number, this.label, this.edge);

  final String number;
  final String label;
  final Color? edge;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label: $number',
    excludeSemantics: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 9, 4, 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          border: Border(
            top: BorderSide(
              color: edge ?? Colors.white.withValues(alpha: 0.25),
              width: 3,
            ),
          ),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Players extends StatelessWidget {
  const _Players({
    required this.players,
    required this.photos,
    required this.by,
    required this.onSort,
    required this.photo,
  });

  final List<TeamPlayer> players;
  final Map<String, String?> photos;
  final StatCategory by;
  final ValueChanged<StatCategory> onSort;

  /// How wide the round photo is.
  final double photo;

  /// The names come first: 30 on a phone, up to 58 where there is room.
  static double _columnFor(double width) =>
      ((width - 240) / TeamPlayer.columns.length).clamp(30, 58);

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) {
      return const NoStatsYet(
        category: StatCategory.goals,
        title: 'No player has a number yet',
        line: 'Goals, assists, cards and clean sheets show here.',
      );
    }
    return LayoutBuilder(
      builder: (context, size) => _list(
        _columnFor(size.maxWidth),
        largeText: MediaQuery.textScalerOf(context).scale(1) > 1.2,
      ),
    );
  }

  Widget _list(double column, {required bool largeText}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${players.length} '
          '${players.length == 1 ? 'player' : 'players'}. '
          'Tap a sign to sort',
          style: const TextStyle(color: AppColors.onNavySoft, fontSize: 12.5),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (final c in TeamPlayer.columns)
              Semantics(
                button: true,
                selected: c == by,
                label: 'Sort by ${c.unit}',
                excludeSemantics: true,
                child: InkWell(
                  key: ValueKey('sort-${c.name}'),
                  onTap: () => onSort(c),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: column,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c == by
                          ? Colors.white.withValues(alpha: 0.2)
                          : null,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(child: StatIcon(c)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (final p in players)
          Container(
            key: ValueKey('my-${p.id}'),
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: statLine)),
            ),
            child: Row(
              children: [
                StatPhoto(name: p.name, url: photos[p.id], size: photo),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: largeText ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          // A long name in smaller letters, to be read whole
                          fontSize: p.name.length > 22 ? 13 : 14,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                        ),
                      ),
                      if (p.others.isNotEmpty)
                        Text(
                          p.others,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.onNavySoft,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                for (final c in TeamPlayer.columns)
                  SizedBox(
                    width: column,
                    // Large text: a number never takes two lines
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        p.count(c) == 0 ? '–' : '${p.count(c)}',
                        semanticsLabel: '${p.count(c)} ${c.unit}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: p.count(c) == 0
                              ? Colors.white.withValues(alpha: 0.35)
                              : c == by
                              ? AppColors.ghanaGold
                              : Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
