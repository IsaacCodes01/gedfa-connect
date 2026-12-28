import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/player_grid.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// What every sheet of the report needs to know about the match.
class ReportContext {
  const ReportContext({
    required this.fixture,
    required this.report,
    required this.clock,
    required this.subsBase,
    this.nowMinute,
  });

  final Fixture fixture;
  final MatchReport report;
  final MatchClock clock;

  /// Substitutions allowed (League settings).
  final int subsBase;

  /// Live log: the minute being played, to start the minute box on.
  final int? nowMinute;

  FixtureSide side(String teamId) =>
      fixture.isHome(teamId) ? fixture.home : fixture.away;
}

Future<T?> _open<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SheetKeyboardSpace(child: child),
    );

/// Adds a goal (or a missed penalty, HT5), a card or a substitution: first
/// who, then the minute and the rest. With [personId] (tapped on the laptop) the first step is
/// done already. Gives the event, or null when closed.
Future<MatchEvent?> showAddEventSheet(
  BuildContext context,
  ReportContext match, {
  required MatchEventType type,
  String? teamId,
  String? personId,
  CardColour card = CardColour.yellow,
}) => _open(
  context,
  _EventSheet(
    match: match,
    type: type,
    teamId: teamId ?? match.report.homeId,
    personId: personId,
    card: card,
  ),
);

Future<MatchEvent?> showCorrectEventSheet(
  BuildContext context,
  ReportContext match,
  MatchEvent event,
) => _open(
  context,
  _EventSheet(
    match: match,
    type: event.type,
    teamId: event.teamId,
    editing: event,
  ),
);

/// What to do with the event that was tapped.
enum EventChoice { correct, remove, assist }

Future<EventChoice?> showEventSheet(
  BuildContext context,
  ReportContext match,
  MatchEvent event,
) => _open(context, _ViewSheet(match: match, event: event));

/// Who made the last pass: a player ID, '' for "No assist", null = closed.
Future<String?> showAssistSheet(
  BuildContext context,
  ReportContext match,
  MatchEvent goal,
) => _open(
  context,
  _SheetFrame(
    glyph: MatchGlyph.assist,
    title: 'Assist',
    subtitle:
        "For ${match.report.personText(goal.teamId, goal.playerId, name: shortName)}'s "
        'goal, ${goal.minuteText}',
    child: Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (goal.assistId != null)
            OptionRow(
              title: 'No assist',
              selected: false,
              onTap: () => Navigator.of(context).pop(''),
            ),
          PlayerGrid(
            fixture: match.fixture,
            report: match.report,
            teamId: goal.teamId,
            selectedId: goal.assistId,
            canPick: (p, _) =>
                p.id != goal.playerId &&
                match.report.problemOf(
                      goal.withAssist(p.id),
                      clock: match.clock,
                      subsBase: match.subsBase,
                    ) ==
                    null,
            onPick: (id) => Navigator.of(context).pop(id),
          ),
        ],
      ),
    ),
  ),
);

/// What happened to the player tapped on the laptop.
Future<(MatchEventType, CardColour)?> showWhatHappenedSheet(
  BuildContext context,
  ReportContext match, {
  required String teamId,
  required String personId,
}) {
  final report = match.report;
  final state = report.stateOf(teamId, personId);
  final player = report.squad(teamId).player(personId);
  return _open(
    context,
    _SheetFrame(
      leading: player == null
          ? null
          : NumberShirt(
              colour: NumberShirt.colourFor(
                match.fixture,
                teamId,
                goalkeeper: player.goalkeeper,
              ),
              number: player.number,
              size: 40,
            ),
      title:
          player?.name ?? report.squad(teamId).official(personId)?.name ?? '',
      subtitle: match.side(teamId).name,
      child: Builder(
        builder: (context) {
          Widget row(
            MatchGlyph glyph,
            String text,
            MatchEventType type, {
            CardColour card = CardColour.yellow,
            bool enabled = true,
            String? help,
          }) => ListTile(
            enabled: enabled,
            leading: Opacity(
              opacity: enabled ? 1 : 0.4,
              child: MatchIcon(glyph, size: 26),
            ),
            title: Text(text),
            subtitle: help == null ? null : Text(help),
            onTap: () => Navigator.of(context).pop((type, card)),
          );
          return Column(
            children: [
              if (player != null)
                row(
                  MatchGlyph.goal,
                  'Goal',
                  MatchEventType.goal,
                  help: 'Or a missed penalty',
                  enabled: state.played,
                ),
              row(
                state.yellows > 0 ? MatchGlyph.secondYellow : MatchGlyph.yellow,
                state.yellows > 0 ? 'Second yellow card' : 'Yellow card',
                MatchEventType.card,
              ),
              row(
                MatchGlyph.red,
                'Red card',
                MatchEventType.card,
                card: CardColour.red,
              ),
              if (player != null)
                row(
                  MatchGlyph.sub,
                  'Goes off',
                  MatchEventType.sub,
                  enabled: state.onPitch,
                ),
              const SizedBox(height: 12),
            ],
          );
        },
      ),
    ),
  );
}

/// The added time of one half: minutes, or null when closed.
Future<int?> showAddedTimeSheet(
  BuildContext context, {
  required String half,
  required int? value,
}) => _open(context, _AddedTimeSheet(half: half, value: value ?? 0));

// ---------- The frame ----------

/// Title with its icon and Cancel, the content (scrolls), and the button
/// that stays at the bottom.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    this.glyph,
    this.leading,
    required this.title,
    required this.subtitle,
    this.close = 'Cancel',
    required this.child,
    this.footer,
  });

  final MatchGlyph? glyph;
  final Widget? leading;
  final String title;
  final String subtitle;
  final String close;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final icon =
        leading ?? (glyph == null ? null : MatchIcon(glyph!, size: 28));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
          child: Row(
            children: [
              if (icon != null) ...[icon, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(close),
              ),
            ],
          ),
        ),
        Flexible(child: SingleChildScrollView(child: child)),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: footer,
          ),
      ],
    );
  }
}

/// One choice: a round mark, the words, a small line under them.
class OptionRow extends StatelessWidget {
  const OptionRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.help,
    this.square = false,
  });

  final String title;
  final String? help;
  final bool selected;
  final bool square;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final help = this.help;
    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: !square,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.outline, width: 0.8)),
          ),
          child: Row(
            children: [
              Icon(
                square
                    ? (selected
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded)
                    : (selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded),
                size: 22,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.3,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                    if (help != null)
                      Text(
                        help,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// −, the number you can also tap and type, and +. [added] is the small
/// "+ 2" box beside it, only at the end of a half.
class _NumberRow extends StatelessWidget {
  const _NumberRow({
    required this.controller,
    required this.label,
    required this.onChanged,
    required this.onStep,
    this.prefix,
    this.added,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;
  final ValueChanged<int> onStep;
  final String? prefix;
  final TextEditingController? added;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget step(IconData icon, String tip, int by) => IconButton(
      onPressed: () => onStep(by),
      tooltip: tip,
      icon: Icon(icon, size: 26),
      style: IconButton.styleFrom(
        minimumSize: const Size.square(56),
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkNavPill
            : AppColors.navPill,
        foregroundColor: scheme.onSurface,
      ),
    );
    Widget box(
      TextEditingController c,
      double width,
      double font,
      String label, {
      String? hint,
      String? prefix,
    }) => SizedBox(
      width: width,
      child: Semantics(
        label: label,
        child: TextField(
          controller: c,
          textAlign: TextAlign.center,
          // The numbers keyboard. A laptop can type "45+2" in one go
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
            LengthLimitingTextInputFormatter(6),
          ],
          style: TextStyle(fontSize: font, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            hintText: hint,
            prefixText: prefix,
            prefixStyle: TextStyle(
              fontSize: font,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
            filled: false,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 6),
            border: const UnderlineInputBorder(),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: scheme.primary, width: 2),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: scheme.primary, width: 3),
            ),
          ),
          // A tap selects the number, so typing replaces it
          onTap: () => c.selection = TextSelection(
            baseOffset: 0,
            extentOffset: c.text.length,
          ),
          onChanged: (_) => onChanged(),
        ),
      ),
    );

    final added = this.added;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      // With the added time box it is a little too wide for a 320 px phone
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            step(Icons.remove_rounded, 'One less', -1),
            const SizedBox(width: 12),
            box(controller, 96, 36, label, prefix: prefix),
            if (added != null) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  '+',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
              ),
              box(added, 48, 26, 'Added time', hint: '0'),
            ],
            const SizedBox(width: 12),
            step(Icons.add_rounded, 'One more', 1),
          ],
        ),
      ),
    );
  }
}

/// The small line under the minute: how to type it, or what is wrong.
class _HintLine extends StatelessWidget {
  const _HintLine(this.problem);

  final String? problem;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = problem;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      child: Text(
        p ?? 'Tap the number to type it',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: p == null ? FontWeight.w400 : FontWeight.w600,
          color: p == null ? scheme.onSurfaceVariant : scheme.error,
        ),
      ),
    );
  }
}

// ---------- Adding and correcting ----------

class _EventSheet extends StatefulWidget {
  const _EventSheet({
    required this.match,
    required this.type,
    required this.teamId,
    this.personId,
    this.card = CardColour.yellow,
    this.editing,
  });

  final ReportContext match;
  final MatchEventType type;
  final String teamId;
  final String? personId;
  final CardColour card;
  final MatchEvent? editing;

  @override
  State<_EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends State<_EventSheet> {
  late String _team = widget.teamId;
  late String? _person = widget.editing?.playerId ?? widget.personId;
  late String? _on = widget.editing?.onId;
  late GoalKind _goal = widget.editing?.goal ?? GoalKind.open;

  /// "Penalty missed" is chosen: not a goal.
  late bool _missed = widget.editing?.isMiss ?? false;
  late String? _assist = widget.editing?.assistId;
  bool _pickingAssist = false;
  late CardColour _card = widget.editing?.card ?? widget.card;
  late String? _reason = widget.editing?.reason;
  late bool _serious = widget.editing?.serious ?? false;
  late bool _typed;
  late final TextEditingController _minute;
  late final TextEditingController _added;
  late final TextEditingController _own;

  /// The goal sheet: a goal, or the penalty that wasn't one.
  bool get _isGoalSheet =>
      widget.type == MatchEventType.goal || widget.type == MatchEventType.miss;
  bool get _canHaveAssist => _isGoalSheet && !_missed && _goal.canHaveAssist;

  MatchReport get _report => widget.match.report;
  MatchClock get _clock => widget.match.clock;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    final last = _report.timeline.lastOrNull;
    _minute = TextEditingController(
      text: '${e?.minute ?? widget.match.nowMinute ?? last?.minute ?? 1}',
    );
    _added = TextEditingController(
      text: (e?.added ?? 0) > 0 ? '${e!.added}' : '',
    );
    final reason = e?.reason;
    _typed = reason != null && !_reasons.contains(reason);
    _own = TextEditingController(text: _typed ? reason : '');
  }

  @override
  void dispose() {
    _minute.dispose();
    _added.dispose();
    _own.dispose();
    super.dispose();
  }

  bool get _isOfficial => _report.squad(_team).official(_person) != null;

  List<String> get _reasons => switch (widget.type) {
    MatchEventType.sub => ReportReasons.substitution,
    MatchEventType.card =>
      _isOfficial
          ? (_card == CardColour.red
                ? ReportReasons.teamOfficialRed
                : ReportReasons.teamOfficial)
          : _card == CardColour.red
          ? ReportReasons.red
          : ReportReasons.yellow,
    MatchEventType.goal || MatchEventType.miss => const [],
  };

  /// The minute and added time as typed; null = not a number.
  (int?, int?) get _time {
    final typed = MatchClock.parse(_minute.text);
    if (typed == null) return (null, 0);
    if (typed.$2 > 0) return typed;
    // The + box only counts while it shows
    if (!_clock.isEdge(typed.$1)) return (typed.$1, 0);
    final box = _added.text.trim();
    return (typed.$1, box.isEmpty ? 0 : int.tryParse(box));
  }

  MatchEvent _event(int minute, int added) {
    final reason = _typed ? _own.text.trim() : _reason;
    final old = widget.editing;
    return MatchEvent(
      id: old?.id ?? _report.nextId,
      type: !_isGoalSheet
          ? widget.type
          : _missed
          ? MatchEventType.miss
          : MatchEventType.goal,
      teamId: _team,
      playerId: _person!,
      minute: minute,
      added: added,
      goal: _goal,
      assistId: _canHaveAssist ? _assist : null,
      card: _card,
      onId: _on,
      reason: reason == null || reason.isEmpty ? null : reason,
      serious: _serious && reason != null && reason.isNotEmpty,
    );
  }

  void _step(int by) {
    final now = _time.$1 ?? 1;
    setState(() {
      _minute.text = '${(now + by).clamp(1, _clock.last)}';
      _added.clear();
    });
  }

  @override
  Widget build(BuildContext context) => switch ((_person, _on)) {
    (null, _) => _who(context),
    (_, null) when widget.type == MatchEventType.sub => _whoComesOn(context),
    _ when _pickingAssist => _whoAssisted(context),
    _ => _details(context),
  };

  // Step 1: who
  Widget _who(BuildContext context) {
    final m = widget.match;
    final isSub = widget.type == MatchEventType.sub;
    return _SheetFrame(
      glyph: switch (widget.type) {
        MatchEventType.goal || MatchEventType.miss => MatchGlyph.goal,
        MatchEventType.card => MatchGlyph.yellow,
        MatchEventType.sub => MatchGlyph.sub,
      },
      title: switch (widget.type) {
        MatchEventType.goal || MatchEventType.miss => 'Goal',
        MatchEventType.card => 'Card',
        MatchEventType.sub => 'Substitution',
      },
      subtitle: switch (widget.type) {
        MatchEventType.goal ||
        MatchEventType.miss => 'Who scored, or missed a penalty?',
        MatchEventType.card => 'Who gets the card?',
        MatchEventType.sub => 'Who goes off?',
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamSwitch(
            fixture: m.fixture,
            teamId: _team,
            onChanged: (id) => setState(() => _team = id),
          ),
          if (isSub) _SubsLine(match: m, teamId: _team),
          PlayerGrid(
            fixture: m.fixture,
            report: _report,
            teamId: _team,
            showOfficials: widget.type == MatchEventType.card,
            // Someone who went off may still have scored before that
            canPick: (_, s) => switch (widget.type) {
              MatchEventType.goal || MatchEventType.miss => s.played,
              MatchEventType.card => true,
              MatchEventType.sub => s.onPitch,
            },
            onPick: (id) => setState(() => _person = id),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // Step 2 of a substitution: who comes on
  Widget _whoComesOn(BuildContext context) => _SheetFrame(
    glyph: MatchGlyph.sub,
    title: 'Substitution',
    subtitle:
        'Who comes on for '
        '${_report.personText(_team, _person, name: shortName)}?',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubsLine(match: widget.match, teamId: _team),
        PlayerGrid(
          fixture: widget.match.fixture,
          report: _report,
          teamId: _team,
          showStarters: false,
          canPick: (_, s) => s.cameOn == null && s.sentOff == null,
          onPick: (id) => setState(() => _on = id),
        ),
        const SizedBox(height: 12),
      ],
    ),
  );

  // The assist, before the goal is added: back to the goal after it
  Widget _whoAssisted(BuildContext context) {
    void pick(String? id) => setState(() {
      _assist = id;
      _pickingAssist = false;
    });
    final (minute, added) = _time;
    return _SheetFrame(
      glyph: MatchGlyph.assist,
      title: 'Assist',
      subtitle:
          "For ${_report.personText(_team, _person, name: shortName)}'s goal",
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OptionRow(
            title: 'No assist',
            selected: _assist == null,
            onTap: () => pick(null),
          ),
          PlayerGrid(
            fixture: widget.match.fixture,
            report: _report,
            teamId: _team,
            selectedId: _assist,
            canPick: (p, _) =>
                p.id != _person &&
                minute != null &&
                _report.problemOf(
                      _event(minute, added ?? 0).withAssist(p.id),
                      clock: _clock,
                      subsBase: widget.match.subsBase,
                    ) ==
                    null,
            onPick: pick,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // Last step: when, and why
  Widget _details(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (minute, added) = _time;
    final isCard = widget.type == MatchEventType.card;
    final isSub = widget.type == MatchEventType.sub;

    var problem = _clock.problem(minute, added);
    MatchEvent? event;
    if (problem == null) {
      event = _event(minute!, added!);
      problem = _report.problemOf(
        event,
        clock: _clock,
        subsBase: widget.match.subsBase,
        entering: true,
      );
    }
    final after = event == null ? null : _report.withEvent(event);
    final second = event != null && after!.isSecondYellow(event);
    final reasonMissing =
        (_typed && _own.text.trim().isEmpty) ||
        (event != null && after!.needsReason(event));
    final verb = widget.editing == null ? 'Add' : 'Save';
    final what = isSub
        ? 'substitution'
        : isCard
        ? 'card'
        : _missed
        ? 'missed penalty'
        : 'goal';

    final glyph = switch (widget.type) {
      MatchEventType.goal || MatchEventType.miss =>
        _missed
            ? MatchGlyph.penaltyMissed
            : switch (_goal) {
                GoalKind.penalty => MatchGlyph.penalty,
                GoalKind.own => MatchGlyph.ownGoal,
                _ => MatchGlyph.goal,
              },
      MatchEventType.card =>
        _card == CardColour.red
            ? MatchGlyph.red
            : second
            ? MatchGlyph.secondYellow
            : MatchGlyph.yellow,
      MatchEventType.sub =>
        event == null ? MatchGlyph.sub : MatchGlyph.of(event),
    };
    String who(String? id) => _report.personText(_team, id, name: shortName);

    return _SheetFrame(
      glyph: glyph,
      title: isSub
          ? '${who(_on)} for ${who(_person)}'
          : _isGoalSheet
          ? '${_missed ? 'Penalty missed' : 'Goal'}'
                '${minute == null ? '' : ", ${MatchClock.text(minute, added ?? 0)}"}'
          : who(_person),
      subtitle: _isGoalSheet
          ? '${who(_person)} · ${widget.match.side(_team).name}'
          : widget.match.side(_team).name,
      footer: FilledButton(
        onPressed: problem != null || reasonMissing || event == null
            ? null
            : () => Navigator.of(context).pop(event),
        child: OneLine(
          Text(
            problem != null
                ? 'Check the entry'
                : reasonMissing
                ? 'Pick or type a reason'
                : '$verb $what · ${event!.minuteText}',
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isCard)
            _Segments(
              items: [
                (
                  second ? MatchGlyph.secondYellow : MatchGlyph.yellow,
                  second ? 'Second yellow' : 'Yellow',
                ),
                (MatchGlyph.red, 'Red'),
              ],
              selected: _card.index,
              onChanged: (i) => setState(() {
                if (_card.index == i) return;
                _card = CardColour.values[i];
                _reason = null;
              }),
            ),
          _NumberRow(
            controller: _minute,
            label: 'Minute',
            added:
                minute != null &&
                    _clock.isEdge(minute) &&
                    !_minute.text.contains('+')
                ? _added
                : null,
            onChanged: () => setState(() {}),
            onStep: _step,
          ),
          _HintLine(problem),
          if (_isGoalSheet) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(
                'How?',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            _HowBoxes(
              selected: _missed ? null : _goal,
              onChanged: (kind) => setState(() {
                _missed = kind == null;
                // A missed penalty turned back into a goal starts open
                _goal = kind ?? GoalKind.open;
              }),
            ),
            if (_missed || _goal == GoalKind.own)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  _missed
                      ? 'The score stays the same.'
                      : 'Counts for ${widget.match.side(_report.otherTeam(_team)).name}.',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (_canHaveAssist)
              _AssistRow(
                assist: _assist == null ? null : who(_assist),
                onTap: () => setState(() => _pickingAssist = true),
              ),
          ],
          if (isSub || isCard) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
              child: Text(
                isSub
                    ? 'Reason, only if there was one'
                    : second
                    ? 'Reason: second yellow card'
                    : _report.live
                    ? 'Reason (the referee can add it later)'
                    : 'Reason',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (!second) ..._reasonRows(optional: isSub),
          ],
        ],
      ),
    );
  }

  /// Another substitution before this one was the team's concussion
  /// substitute.
  bool get _concussionUsed {
    final (minute, added) = _time;
    final others = widget.editing == null
        ? _report
        : _report.withoutEvent(widget.editing!.id);
    final first = others.concussionSub(_team);
    return first != null &&
        (minute == null || first.at <= minute * 100 + (added ?? 0));
  }

  List<Widget> _reasonRows({required bool optional}) => [
    for (final r in _reasons)
      OptionRow(
        title: r,
        help: r == ReportReasons.headInjury && _concussionUsed
            ? ReportReasons.headInjuryAgain
            : ReportReasons.help(r),
        selected: !_typed && _reason == r,
        onTap: () => setState(() {
          // A substitution's reason can be taken off again with a tap
          _reason = optional && !_typed && _reason == r ? null : r;
          _typed = false;
        }),
      ),
    OptionRow(
      title: 'Type your own',
      selected: _typed,
      onTap: () => setState(() => _typed = !(optional && _typed)),
    ),
    if (_typed)
      Padding(
        padding: const EdgeInsets.fromLTRB(54, 0, 20, 12),
        child: TextField(
          controller: _own,
          autofocus: _own.text.isEmpty,
          maxLength: ReportReasons.maxLength,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
          decoration: const InputDecoration(hintText: 'A few words'),
          onChanged: (_) => setState(() {}),
        ),
      ),
    if (optional && (_typed || _reason != null))
      OptionRow(
        title: 'Serious injury',
        help: 'Note it for the FA',
        square: true,
        selected: _serious,
        onTap: () => setState(() => _serious = !_serious),
      ),
  ];
}

/// "1 of 6 substitutions used (1 extra: OJO head injury)"
class _SubsLine extends StatelessWidget {
  const _SubsLine({required this.match, required this.teamId});

  final ReportContext match;
  final String teamId;

  @override
  Widget build(BuildContext context) {
    final r = match.report;
    final other = r.otherTeam(teamId);
    final extra = r.concussionSub(other) != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Text(
        '${r.subsUsed(teamId)} of ${r.subsAllowed(teamId, match.subsBase)} '
        'substitutions used'
        '${!extra ? '' : ' (1 extra: ${match.side(other).shortName} head injury)'}',
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// How a goal was scored, or that the penalty was missed (HT5): six boxes,
/// three in a row, one of them blue.
class _HowBoxes extends StatelessWidget {
  const _HowBoxes({required this.selected, required this.onChanged});

  /// Null = Penalty missed.
  final GoalKind? selected;
  final ValueChanged<GoalKind?> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget box(GoalKind? kind) {
      final chosen = kind == selected;
      return Expanded(
        child: Semantics(
          button: true,
          selected: chosen,
          child: Material(
            color: chosen ? scheme.primary : scheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: chosen ? scheme.primary : scheme.outline,
                width: 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(kind),
              child: Container(
                constraints: const BoxConstraints(minHeight: 58),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                alignment: Alignment.center,
                child: OneLine(
                  Text(
                    kind?.label ?? 'Penalty\nmissed',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: chosen ? scheme.onPrimary : scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget row(List<GoalKind?> kinds) => Row(
      children: [
        for (final (i, k) in kinds.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          box(k),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 9, 20, 8),
      child: Column(
        children: [
          row(const [GoalKind.open, GoalKind.header, GoalKind.freeKick]),
          const SizedBox(height: 8),
          row(const [GoalKind.penalty, GoalKind.own, null]),
        ],
      ),
    );
  }
}

/// The boot: "Add the assist", or who made it. A tap chooses the player.
class _AssistRow extends StatelessWidget {
  const _AssistRow({required this.assist, required this.onTap});

  /// "8 F. Gyan"; null = none yet.
  final String? assist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    leading: const MatchIcon(MatchGlyph.assist, size: 28),
    title: Text(
      assist ?? 'Add the assist',
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(assist == null ? 'If there was one' : 'Assist'),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}

/// Two or three choices in one row, each with its drawn icon.
class _Segments extends StatelessWidget {
  const _Segments({
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final List<(MatchGlyph, String)> items;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outline),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (final (i, item) in items.indexed)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected
                          ? (dark ? AppColors.darkNavPill : AppColors.navPill)
                          : null,
                      border: Border(
                        bottom: BorderSide(
                          width: 3,
                          color: i == selected
                              ? scheme.primary
                              : Colors.transparent,
                        ),
                      ),
                    ),
                    child: OneLine(
                      Row(
                        children: [
                          MatchIcon(item.$1, size: 20),
                          const SizedBox(width: 6),
                          Text(
                            item.$2,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------- Looking at an event ----------

class _ViewSheet extends StatelessWidget {
  const _ViewSheet({required this.match, required this.event});

  final ReportContext match;
  final MatchEvent event;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final r = match.report;
    final squad = r.squad(e.teamId);
    final second = r.isSecondYellow(e);
    final glyph = MatchGlyph.of(e, secondYellow: second);
    final scheme = Theme.of(context).colorScheme;

    Widget person(
      String? id,
      Widget detail, {
      Widget? trailing,
      VoidCallback? onTap,
    }) {
      final p = squad.player(id);
      return ListTile(
        leading: p == null
            ? const SizedBox(width: 40, child: Icon(Icons.person_outline))
            : NumberShirt(
                colour: NumberShirt.colourFor(
                  match.fixture,
                  e.teamId,
                  goalkeeper: p.goalkeeper,
                ),
                number: p.number,
                size: 40,
              ),
        title: Text(
          p?.name ?? squad.official(id)?.name ?? 'Unknown',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: detail,
        trailing: trailing,
        onTap: onTap,
      );
    }

    Widget onOff(bool on) {
      final reason = on ? null : e.reason;
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${on ? 'On' : 'Off'} at ${e.minuteText}',
              style: TextStyle(
                color: OnOffArrow.colour(context, on: on),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (reason != null) TextSpan(text: ' · $reason'),
          ],
        ),
      );
    }

    final reason = second
        ? 'Second yellow card'
        : r.needsReason(e)
        ? 'Reason needed'
        : e.reason ?? (e.isCard ? 'No reason yet' : '');

    return _SheetFrame(
      glyph: glyph,
      title: '${glyph.label} · ${e.minuteText}',
      subtitle: match.side(e.teamId).name,
      close: 'Close',
      footer: Row(
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(EventChoice.remove),
            style: TextButton.styleFrom(
              foregroundColor: scheme.error,
              minimumSize: const Size(88, 48),
            ),
            child: const Text('Remove'),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(EventChoice.correct),
              child: const OneLine(Text('Correct it')),
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          if (e.isSub) ...[
            person(e.onId, onOff(true)),
            person(e.playerId, onOff(false)),
          ] else
            person(
              e.playerId,
              Text(
                e.isCard
                    ? reason
                    : e.isMiss
                    ? 'The score stayed the same'
                    : switch (e.goal) {
                        GoalKind.open => 'Scored',
                        GoalKind.own =>
                          'Own goal, counts for '
                              '${match.side(r.otherTeam(e.teamId)).name}',
                        final kind => kind.label,
                      },
              ),
            ),
          if (e.canHaveAssist)
            if (e.assistId case final assist?)
              person(
                assist,
                const Text('Assist'),
                trailing: Text(
                  'Change',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
                onTap: () => Navigator.of(context).pop(EventChoice.assist),
              )
            else
              ListTile(
                leading: SizedBox(
                  width: 40,
                  child: Center(
                    child: MatchIcon(
                      MatchGlyph.assist,
                      size: 28,
                      color: scheme.primary,
                    ),
                  ),
                ),
                title: const Text(
                  'Add the assist',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('If there was one'),
                onTap: () => Navigator.of(context).pop(EventChoice.assist),
              ),
          if (e.serious)
            const ListTile(
              leading: SizedBox(
                width: 40,
                child: Icon(Icons.medical_services_outlined),
              ),
              title: Text('Serious injury', style: TextStyle(fontSize: 14)),
              subtitle: Text('Noted for the FA only'),
            ),
        ],
      ),
    );
  }
}

// ---------- Added time ----------

class _AddedTimeSheet extends StatefulWidget {
  const _AddedTimeSheet({required this.half, required this.value});

  final String half;
  final int value;

  @override
  State<_AddedTimeSheet> createState() => _AddedTimeSheetState();
}

class _AddedTimeSheetState extends State<_AddedTimeSheet> {
  late final _text = TextEditingController(text: '${widget.value}');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  int? get _value => int.tryParse(_text.text.replaceAll(RegExp(r'[+ ]'), ''));

  @override
  Widget build(BuildContext context) {
    final v = _value;
    final ok = v != null && v >= 0 && v <= MatchClock.maxAdded;
    return _SheetFrame(
      leading: const Icon(Icons.more_time_rounded, size: 28),
      title: 'Added time',
      subtitle: widget.half,
      footer: FilledButton(
        onPressed: ok ? () => Navigator.of(context).pop(v) : null,
        child: Text(ok ? 'Save · +$v' : 'Check the added time'),
      ),
      child: Column(
        children: [
          _NumberRow(
            controller: _text,
            label: 'Added time in minutes',
            prefix: '+',
            onChanged: () => setState(() {}),
            onStep: (by) => setState(
              () => _text.text =
                  '${((v ?? 0) + by).clamp(0, MatchClock.maxAdded)}',
            ),
          ),
          _HintLine(
            ok ? null : 'Added time goes from 0 to ${MatchClock.maxAdded}',
          ),
        ],
      ),
    );
  }
}
