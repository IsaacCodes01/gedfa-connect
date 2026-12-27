import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/side_pager.dart';
import 'package:gedfa_connect/features/fixtures/domain/cup.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/result_card.dart';

/// What kind of match it was: a small picture on the result.
enum _Kind {
  league('League', Icons.leaderboard_rounded),
  cup('Cup', Icons.emoji_events_rounded),
  gala('Gala', Icons.festival_rounded);

  const _Kind(this.label, this.icon);
  final String label;
  final IconData icon;

  static _Kind of(Fixture f, Map<String, Cup> cups) => !f.isCupMatch
      ? league
      : cups[f.competitionId]?.isGala ?? false
      ? gala
      : cup;
}

/// Recent results (HT4): the last five of the side on the pill (Division,
/// U13…, All), newest first: W / D / L, the score (home team first, Isaac,
/// 27 Dec 2026), the opponent and a league, cup or gala picture. One side: no pills. A tap opens the match.
class RecentResultsCard extends StatelessWidget {
  const RecentResultsCard({
    super.key,
    required this.fixtures,
    required this.sides,
    required this.teamId,
    required this.cups,
    required this.chosen,
    required this.onChosen,
    required this.onOpen,
  });

  final List<Fixture> fixtures;
  final List<TeamSide> sides;
  final String teamId;
  final Map<String, Cup> cups;

  /// The pill chosen last; another word (or null) = the first pill.
  final String? chosen;
  final ValueChanged<String> onChosen;
  final ValueChanged<Fixture> onOpen;

  static const all = 'All';

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final pills = [for (final s in sides) s.label, if (sides.length > 1) all];
    final at = pills.indexOf(chosen ?? '').clamp(0, pills.length);
    final showAll = pills.isNotEmpty && pills[at] == all;
    final results = lastResults(
      fixtures,
      side: showAll ? null : sides.elementAtOrNull(at),
    );
    final kinds = {for (final f in results) _Kind.of(f, cups)};
    final small = TextStyle(fontSize: 11.5, color: muted);

    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pills.length > 1) ...[
            ClipRect(
              child: HomePills(
                labels: pills,
                selected: at,
                onChanged: (i) => onChosen(pills[i]),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (results.isEmpty)
            Text(
              'No results yet. A score shows here when the referee sends the '
              'match report.',
              style: TextStyle(fontSize: 12.5, color: muted),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 5; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: i < results.length
                        ? _Chip(
                            fixture: results[i],
                            teamId: teamId,
                            kind: _Kind.of(results[i], cups),
                            showSide: showAll,
                            onTap: () => onOpen(results[i]),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final k in _Kind.values)
                  if (kinds.contains(k)) ...[
                    Icon(k.icon, size: 14, color: muted),
                    const SizedBox(width: 4),
                    Text(k.label, style: small),
                    const SizedBox(width: 14),
                  ],
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: OneLine(Text('Newest first', style: small)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.fixture,
    required this.teamId,
    required this.kind,
    required this.showSide,
    required this.onTap,
  });

  final Fixture fixture;
  final String teamId;
  final _Kind kind;

  /// "Div", "U15" at the top (All only).
  final bool showSide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final score = f.result!.counted!;
    // The home team's goals first, as on a scoreboard: an away win is 0–1
    final goals = '${score.home}–${score.away}';
    final mark = ResultMark.of(f, teamId, score)!;
    final tone = switch (mark) {
      ResultMark.win => AccentTone.green,
      ResultMark.draw => AccentTone.grey,
      ResultMark.loss => AccentTone.red,
    };
    final opponent = f.opponentOf(teamId).shortName;

    return Semantics(
      button: true,
      label:
          '${switch (mark) {
            ResultMark.win => 'Won',
            ResultMark.draw => 'Drew',
            ResultMark.loss => 'Lost',
          }} $goals ${f.isHome(teamId) ? 'at home' : 'away'} '
          'against $opponent, '
          '${f.competitionLabel} ${kind.label}',
      excludeSemantics: true,
      child: Material(
        color: tone.background(dark),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(3, 7, 3, 6),
            child: Column(
              children: [
                if (showSide)
                  Container(
                    margin: const EdgeInsets.only(bottom: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: OneLine(
                      Text(
                        f.ageGroup?.label ?? 'Div',
                        style: const TextStyle(
                          fontSize: 10,
                          height: 1.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                Text(
                  mark.letter,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                    color: tone.foreground(dark),
                  ),
                ),
                OneLine(
                  Text(
                    goals,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                OneLine(
                  Text(
                    opponent,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.25,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Icon(kind.icon, size: 14, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
