import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';

/// Season stats on the team's and the referee's Home (Season Stats 2, D):
/// a small navy card. A team chooses My team or the whole league; with no
/// [crest] (a referee) the whole card opens the page.
class SeasonStatsEntry extends StatelessWidget {
  const SeasonStatsEntry({super.key, this.crest});

  final Widget? crest;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final crest = this.crest;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [AppColors.darkNavy, AppColors.darkHeroBlue]
              : const [AppColors.heroDark, AppColors.deepBlue],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: crest == null ? () => context.open(Routes.refereeStats) : null,
          child: Stack(
            children: [
              Positioned(
                right: -40,
                bottom: -60,
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.ghanaGold.withValues(alpha: 0.12),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.ghanaGold.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.leaderboard_rounded,
                            color: AppColors.ghanaGold,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Season stats',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                crest == null
                                    ? 'Goals, assists, cards and clean sheets'
                                    : 'Goals, assists and cards this season',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (crest == null)
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white,
                          ),
                      ],
                    ),
                    if (crest != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _button(
                            context,
                            crest,
                            'My team',
                            Routes.teamStats(mine: true),
                          ),
                          const SizedBox(width: 8),
                          _button(
                            context,
                            const Icon(
                              Icons.emoji_events_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                            'Whole league',
                            Routes.teamStats(),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _button(
    BuildContext context,
    Widget picture,
    String words,
    String route,
  ) => Expanded(
    child: Semantics(
      button: true,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.open(route),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                picture,
                const SizedBox(width: 7),
                Flexible(
                  child: OneLine(
                    Text(
                      words,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
