import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// A small shirt in the colour worn in this match, with the number on it.
class NumberShirt extends StatelessWidget {
  const NumberShirt({
    super.key,
    required this.colour,
    this.number,
    this.size = 36,
  });

  final Color colour;
  final int? number;
  final double size;

  /// The shirt a player of [teamId] wears in [f] (the goalkeeper's too).
  static Color colourFor(Fixture f, String teamId, {bool goalkeeper = false}) {
    final home = f.isHome(teamId);
    final side = home ? f.home : f.away;
    return shirtColourOf(
      side,
      goalkeeper ? (home ? f.kits.homeGk : f.kits.awayGk) : f.kitOf(teamId),
    );
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _ShirtPainter(
      colour,
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.45),
    ),
    child: SizedBox.square(
      dimension: size,
      child: number == null
          ? null
          : Align(
              alignment: const Alignment(0, 0.22),
              child: Text(
                '$number',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  // Two digits must stay inside the shirt
                  fontSize: size * (number! > 9 ? 0.3 : 0.36),
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: colour.computeLuminance() > 0.4
                      ? AppColors.ink
                      : Colors.white,
                ),
              ),
            ),
    ),
  );
}

class _ShirtPainter extends CustomPainter {
  const _ShirtPainter(this.colour, this.outline);

  final Color colour;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 40);
    final shirt = Path()
      ..moveTo(13, 4)
      ..lineTo(4, 10)
      ..lineTo(8, 19)
      ..lineTo(12, 17)
      ..lineTo(12, 36)
      ..lineTo(28, 36)
      ..lineTo(28, 17)
      ..lineTo(32, 19)
      ..lineTo(36, 10)
      ..lineTo(27, 4)
      ..cubicTo(25, 8, 15, 8, 13, 4)
      ..close();
    canvas
      ..drawPath(shirt, Paint()..color = colour)
      ..drawPath(
        shirt,
        Paint()
          ..color = outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ShirtPainter old) =>
      old.colour != colour || old.outline != outline;
}

/// The two teams side by side: tap one to see its players.
class TeamSwitch extends StatelessWidget {
  const TeamSwitch({
    super.key,
    required this.fixture,
    required this.teamId,
    required this.onChanged,
  });

  final Fixture fixture;
  final String teamId;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tab(FixtureSide s) {
      final on = s.id == teamId;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: InkWell(
            onTap: () => onChanged(s.id),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    width: 3,
                    color: on ? AppColors.ghanaGold : scheme.outline,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  NumberShirt(
                    colour: NumberShirt.colourFor(fixture, s.id),
                    size: 24,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      s.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: on ? scheme.onSurface : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(children: [tab(fixture.home), tab(fixture.away)]);
  }
}

/// One team's players as numbered shirts, four in a row: who started, the
/// bench and, for a card, the team officials. Small marks show goals,
/// cards and substitutions so far. [canPick] false = dimmed.
class PlayerGrid extends StatelessWidget {
  const PlayerGrid({
    super.key,
    required this.fixture,
    required this.report,
    required this.teamId,
    required this.onPick,
    this.canPick,
    this.showStarters = true,
    this.showOfficials = false,
    this.selectedId,
  });

  final Fixture fixture;
  final MatchReport report;
  final String teamId;
  final ValueChanged<String> onPick;
  final bool Function(ReportPlayer player, PersonState state)? canPick;
  final bool showStarters;
  final bool showOfficials;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    final squad = report.squad(teamId);
    final scheme = Theme.of(context).colorScheme;
    if (squad.isEmpty) {
      final side = fixture.isHome(teamId) ? fixture.home : fixture.away;
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '${side.name} has no team sheet for this match, so there are no '
          'players to choose from.',
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
    Widget group(List<ReportPlayer> players) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (_, box) => Wrap(
          runSpacing: 4,
          children: [
            for (final p in players)
              SizedBox(width: box.maxWidth / 4, child: _cell(context, p)),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showStarters) ...[heading('Started'), group(squad.starters)],
        if (squad.bench.isNotEmpty) ...[heading('Bench'), group(squad.bench)],
        if (showOfficials && squad.officials.isNotEmpty) ...[
          heading('Team officials'),
          for (final o in squad.officials)
            ListTile(
              dense: true,
              selected: o.id == selectedId,
              title: Text(
                o.name,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(o.role),
              onTap: () => onPick(o.id),
            ),
        ],
      ],
    );
  }

  Widget _cell(BuildContext context, ReportPlayer p) {
    final s = report.stateOf(teamId, p.id);
    final enabled = canPick?.call(p, s) ?? true;
    Widget moved(bool on, MatchEvent e) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!on && e.isInjury)
          const Padding(
            padding: EdgeInsets.only(right: 2),
            child: MatchIcon(MatchGlyph.injuryOff, size: 17),
          )
        else
          OnOffArrow(on: on, size: 11),
        Text(
          e.minuteText,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.2),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: OnOffArrow.colour(context, on: on),
          ),
        ),
      ],
    );
    final marks = [
      if (s.goals > 0)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MatchIcon(MatchGlyph.goal, size: 13),
            if (s.goals > 1)
              Text(
                '×${s.goals}',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      if (s.sentOff != null)
        MatchIcon(
          s.yellows > 1 ? MatchGlyph.secondYellow : MatchGlyph.red,
          size: 13,
        )
      else if (s.yellows > 0)
        const MatchIcon(MatchGlyph.yellow, size: 13),
      if (s.cameOn case final e?) moved(true, e),
      if (s.wentOff case final e?) moved(false, e),
    ];

    return Semantics(
      button: true,
      enabled: enabled,
      selected: p.id == selectedId,
      label: '${p.number} ${p.name}',
      excludeSemantics: true,
      onTap: enabled ? () => onPick(p.id) : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.38,
        child: Material(
          color: p.id == selectedId
              ? Theme.of(context).colorScheme.secondaryContainer
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: enabled ? () => onPick(p.id) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 6, 2, 4),
                child: Column(
                  children: [
                    SizedBox(
                      height: 38,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          NumberShirt(
                            colour: NumberShirt.colourFor(
                              fixture,
                              teamId,
                              goalkeeper: p.goalkeeper,
                            ),
                            number: p.number,
                          ),
                          if (marks.isNotEmpty)
                            Positioned(
                              top: -4,
                              // From the shirt's right shoulder outwards,
                              // as wide as it needs ("45+2'" is wider
                              // than the shirt)
                              left: 24.5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: marks,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      shortName(p.name),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
