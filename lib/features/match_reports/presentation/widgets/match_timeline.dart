import 'package:flutter/material.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// The match, minute by minute (4a1, option A): the home side's events on
/// the left, the away side's on the right, the minutes down the middle,
/// and the score and added time at the end of each half.
class MatchTimeline extends StatelessWidget {
  const MatchTimeline({
    super.key,
    required this.report,
    required this.clock,
    required this.kickoff,
    required this.periods,
    required this.subsBase,
    this.onEvent,
    this.onAddedTime,
    this.newId,
    this.closing,
    this.readOnly = false,
  });

  final MatchReport report;
  final MatchClock clock;

  /// "Kick-off 3:00 pm"
  final String kickoff;

  /// How many halves are over (their closing line shows).
  final int periods;
  final int subsBase;
  final ValueChanged<MatchEvent>? onEvent;
  final ValueChanged<int>? onAddedTime;

  /// The event just added: it slides in.
  final int? newId;

  /// "Abandoned at 64'": the last line when it didn't finish.
  final String? closing;

  /// The approved timeline (4c): nothing is asked or marked red.
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outline;
    final events = report.timeline;
    return Stack(
      children: [
        Positioned.fill(
          child: Center(child: Container(width: 2, color: line)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Mark(text: kickoff),
              for (var p = 0; p < clock.edges.length; p++) ...[
                for (final e in events)
                  if (clock.periodOf(e.minute) == p)
                    _EventRow(
                      key: ValueKey(e.id),
                      event: e,
                      report: report,
                      problem: readOnly
                          ? null
                          : report.problemOf(
                              e,
                              clock: clock,
                              subsBase: subsBase,
                            ),
                      isNew: e.id == newId,
                      onTap: onEvent == null ? null : () => onEvent!(e),
                    ),
                if (p < periods) _periodEnd(p),
              ],
              if (closing != null) _Mark(text: closing!, divides: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _periodEnd(int p) {
    final (home, away) = report.score(upTo: clock.edges[p]);
    final added = report.addedTime[p];
    return _Mark(
      text: '${clock.periodEnd(p)} $home–$away',
      added: added != null
          ? '+$added added'
          : readOnly
          ? null
          : 'Added time?',
      missing: added == null,
      divides: true,
      onTap: onAddedTime == null ? null : () => onAddedTime!(p),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({
    required this.text,
    this.added,
    this.missing = false,
    this.divides = false,
    this.onTap,
  });

  final String text;
  final String? added;
  final bool missing;

  /// The end of a half: a faint line to both sides, its ends turned up
  /// towards the half it closes (Isaac, 28 Dec 2026).
  final bool divides;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final added = this.added;
    final colour = missing
        ? scheme.error
        : onTap == null
        ? scheme.onSurfaceVariant
        : scheme.primary;
    final style = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: scheme.onSurfaceVariant,
    );
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: onTap == null ? 36 : 48),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (divides)
              const Positioned.fill(left: 8, right: 8, child: HalfLine()),
            Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              padding: EdgeInsets.symmetric(
                horizontal: divides ? 14 : 10,
                vertical: 3,
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  Text(text, style: style),
                  if (added != null)
                    Container(
                      decoration: onTap == null
                          ? null
                          : BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: colour, width: 1.5),
                              ),
                            ),
                      child: Text(added, style: style.copyWith(color: colour)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The line that separates the halves; the words sit on top of it.
class HalfLine extends StatelessWidget {
  const HalfLine({super.key});

  static const _tick = 7.0;

  @override
  Widget build(BuildContext context) {
    final side = BorderSide(color: Theme.of(context).colorScheme.outline);
    return Center(
      child: Container(
        height: _tick,
        // The line itself runs through the middle of the words
        margin: const EdgeInsets.only(bottom: _tick),
        decoration: BoxDecoration(
          border: Border(left: side, right: side, bottom: side),
        ),
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    super.key,
    required this.event,
    required this.report,
    required this.problem,
    required this.isNew,
    required this.onTap,
  });

  final MatchEvent event;
  final MatchReport report;
  final String? problem;
  final bool isNew;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final scheme = Theme.of(context).colorScheme;
    final home = report.isHomeSide(e);
    final second = report.isSecondYellow(e);
    final glyph = MatchGlyph.of(e, secondYellow: second);

    Widget side = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!home) ...[MatchIcon(glyph), const SizedBox(width: 8)],
        Expanded(
          child: EventText(
            event: e,
            report: report,
            alignEnd: home,
            problem: problem,
          ),
        ),
        if (home) ...[const SizedBox(width: 8), MatchIcon(glyph)],
      ],
    );
    if (isNew && !MediaQuery.disableAnimationsOf(context)) {
      side = TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) => Opacity(
          opacity: 1 - t,
          child: Transform.translate(
            offset: Offset(home ? -40 * t : 40 * t, 0),
            child: child,
          ),
        ),
        child: side,
      );
    }

    return Semantics(
      button: onTap != null,
      label: '${glyph.label}, ${e.minuteText}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: home ? side : const SizedBox()),
                SizedBox(
                  width: 60,
                  child: Center(
                    child: Container(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      constraints: const BoxConstraints(minWidth: 44),
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        e.minuteText,
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: home ? const SizedBox() : side),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Who, and the small grey line under them: the reason, the assist (the
/// boot), "Header", "Own goal", "Penalty missed". What is missing or can't be right
/// is red.
class EventText extends StatelessWidget {
  const EventText({
    super.key,
    required this.event,
    required this.report,
    this.alignEnd = false,
    this.problem,
  });

  final MatchEvent event;
  final MatchReport report;
  final bool alignEnd;
  final String? problem;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final scheme = Theme.of(context).colorScheme;
    String who(String? id) => report.personText(e.teamId, id, name: shortName);
    const strong = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.35,
    );
    final soft = TextStyle(
      fontSize: 11.5,
      height: 1.35,
      color: scheme.onSurfaceVariant,
    );
    final align = alignEnd ? TextAlign.end : TextAlign.start;

    Widget withIcon(Widget icon, String text, TextStyle style) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 4),
        Flexible(
          child: Text(text, style: style, textAlign: align),
        ),
      ],
    );

    final reason = report.isSecondYellow(e)
        ? 'Second yellow card'
        : (e.reason ?? '').trim().isEmpty && e.isCard
        ? 'No reason yet' // the live log: the referee adds it
        : (e.reason ?? '').trim();
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (e.isSub) ...[
          withIcon(const OnOffArrow(on: true), who(e.onId), strong),
          withIcon(const OnOffArrow(on: false), who(e.playerId), strong),
        ] else
          Text(who(e.playerId), style: strong, textAlign: align),
        if (e.kindText case final kind?)
          Text(kind, style: soft, textAlign: align),
        if (e.assistId case final assist? when e.canHaveAssist)
          withIcon(
            MatchIcon(
              MatchGlyph.assist,
              size: 16,
              color: scheme.onSurfaceVariant,
            ),
            who(assist),
            soft,
          ),
        if (report.needsReason(e))
          Text(
            'Reason needed',
            textAlign: align,
            style: soft.copyWith(
              color: scheme.error,
              fontWeight: FontWeight.w600,
            ),
          )
        else if (reason.isNotEmpty)
          Text(reason, style: soft, textAlign: align),
        if (problem case final p?)
          Text(
            p,
            textAlign: align,
            style: soft.copyWith(
              color: scheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}
