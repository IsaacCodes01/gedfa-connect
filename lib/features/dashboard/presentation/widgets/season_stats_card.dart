import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/navy_card.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_leaders.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';

/// The Season stats card (2.12b, mockup D): top scorer, assists, clean
/// sheets, best attack and best defence, with a name and a number since
/// HT6 (the Division's approved reports). A dash until the first one. A tap
/// opens the Season stats page (HT7).
class SeasonStatsCard extends StatelessWidget {
  const SeasonStatsCard({super.key, this.leaders = const SeasonLeaders()});

  final SeasonLeaders leaders;

  @override
  Widget build(BuildContext context) {
    final l = leaders;
    // No icon = the assist, drawn with our own boot (HT1)
    final rows = <(IconData?, String, Leader?)>[
      (Icons.sports_soccer_rounded, 'Top scorer', l.scorer),
      (null, 'Most assists', l.assists),
      (Icons.front_hand_rounded, 'Clean sheets', l.cleanSheets),
      (Icons.local_fire_department_rounded, 'Best attack', l.attack),
      (Icons.security_rounded, 'Best defence', l.defence),
    ];
    return NavyCard(
      title: 'Season stats ${Season.label(Season.current)}',
      line: 'Top scorers, assists, clean sheets and the best teams',
      onOpen: () => context.open(Routes.adminStats),
      child: Column(children: [for (final r in rows) _row(r)]),
    );
  }

  Widget _row((IconData?, String, Leader?) r) {
    final (icon, label, leader) = r;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
      ),
      child: Row(
        children: [
          if (icon == null)
            const MatchIcon(
              MatchGlyph.assist,
              size: 20,
              color: AppColors.ghanaGold,
            )
          else
            Icon(icon, size: 19, color: AppColors.ghanaGold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
          if (leader != null)
            Expanded(
              child: Text(
                leader.others == 0
                    ? leader.name
                    : '${leader.name} +${leader.others}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 30),
            child: Text(
              leader == null ? '—' : '${leader.count}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
