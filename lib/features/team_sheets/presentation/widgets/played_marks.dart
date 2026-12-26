import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/played_match.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// The small box before the number (4c2): P in the starting 11, S came on. Empty
/// for a player who wasn't on the pitch.
class PlayedTick extends StatelessWidget {
  const PlayedTick(this.letter, {super.key});

  final String? letter;

  @override
  Widget build(BuildContext context) {
    final text = letter;
    if (text == null) return const SizedBox.square(dimension: 17);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tone = text == 'P' ? AccentTone.green : AccentTone.blue;
    return Semantics(
      label: text == 'P' ? 'In the starting 11' : 'Came on',
      excludeSemantics: true,
      child: Container(
        width: 17,
        height: 17,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tone.background(isDark),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          text,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 10,
            height: 1,
            fontWeight: FontWeight.w700,
            color: tone.foreground(isDark),
          ),
        ),
      ),
    );
  }
}

/// What stands beside the name: goals, the yellow, on, off (or off
/// injured), sent off, each with its minute.
List<Widget> playedMarks(PlayedMark m) => [
  if (m.goals > 0)
    _Mark(
      icon: const MatchIcon(MatchGlyph.goal, size: 14),
      text: m.goals > 1 ? '×${m.goals}' : '',
      says: m.goals > 1 ? '${m.goals} goals' : 'Goal',
    ),
  if (m.ownGoals > 0)
    _Mark(
      icon: const MatchIcon(MatchGlyph.ownGoal, size: 14),
      text: m.ownGoals > 1 ? '×${m.ownGoals}' : '',
      says: 'Own goal',
    ),
  if (m.yellow case final e?)
    _Mark(
      icon: const MatchIcon(MatchGlyph.yellow, size: 15),
      text: e.minuteText,
      says: 'Yellow card ${e.minuteText}',
    ),
  if (m.on case final e?)
    _Mark(
      icon: const OnOffArrow(on: true),
      text: e.minuteText,
      says: 'Came on ${e.minuteText}',
      on: true,
    ),
  if (m.off case final MatchEvent e)
    _Mark(
      icon: e.isInjury
          ? const MatchIcon(MatchGlyph.injuryOff, size: 16)
          : const OnOffArrow(on: false),
      text: e.minuteText,
      says: '${e.isInjury ? 'Went off injured' : 'Went off'} ${e.minuteText}',
      on: false,
    ),
  if (m.sentOff case final e?)
    _Mark(
      icon: MatchIcon(
        m.isSecondYellow ? MatchGlyph.secondYellow : MatchGlyph.red,
        size: 15,
      ),
      text: e.minuteText,
      says:
          '${m.isSecondYellow ? 'Second yellow card' : 'Red card'} '
          '${e.minuteText}',
      on: false,
    ),
];

class _Mark extends StatelessWidget {
  const _Mark({
    required this.icon,
    required this.text,
    required this.says,
    this.on,
  });

  final Widget icon;
  final String text;

  /// For the screen reader.
  final String says;

  /// Green (came on), red (went off), or grey.
  final bool? on;

  @override
  Widget build(BuildContext context) => Semantics(
    label: says,
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        if (text.isNotEmpty) ...[
          const SizedBox(width: 1),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: switch (on) {
                final on? => OnOffArrow.colour(context, on: on),
                null => Theme.of(context).colorScheme.onSurfaceVariant,
              },
            ),
          ),
        ],
      ],
    ),
  );
}

/// A mark pops in when it arrives, one after the other ([order]). Still
/// for people who switched animations off.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.order, required this.child});

  final int order;
  final Widget child;

  static const _pop = 350;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final wait = 140 * order.clamp(0, 10);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: wait + _pop),
      curve: Interval(wait / (wait + _pop), 1),
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(
          scale: 0.4 + 0.6 * Curves.easeOutBack.transform(t),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// What the marks mean, under the sheet.
class PlayedKey extends StatelessWidget {
  const PlayedKey({super.key, required this.withEvents});

  /// False before kick-off, and for the clubs until the approval: only P is on the sheet.
  final bool withEvents;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 11,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    Widget item(Widget icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 4),
        Text(text, style: style),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: dashboardBorder(context))),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          item(const PlayedTick('P'), 'starting 11'),
          if (withEvents) ...[
            item(const PlayedTick('S'), 'came on'),
            item(const OnOffArrow(on: false), 'off'),
            item(
              const MatchIcon(MatchGlyph.injuryOff, size: 15),
              'off, injured',
            ),
            item(const OnOffArrow(on: true), 'on'),
            item(const MatchIcon(MatchGlyph.red, size: 14), 'sent off'),
          ],
        ],
      ),
    );
  }
}

/// Over a sheet once the report is approved: "Played · Full time 3–1 ·
/// Report approved Sun 20 Dec". If the report couldn't be read, it says so.
class PlayedLine extends StatelessWidget {
  const PlayedLine({super.key, required this.played, required this.onRetry});

  final PlayedMatch? played;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (played?.unreadable ?? false) {
      return LoadProblemLine(title: 'Who played', onRetry: onRetry);
    }
    final line = played?.line;
    if (line == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Text(
        line,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11.5,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
