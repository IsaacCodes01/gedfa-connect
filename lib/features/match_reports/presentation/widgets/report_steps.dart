import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_sheets.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';

/// One page of the report after the timeline (4a3): it scrolls, with the
/// big button (or two) fixed under it.
class ReportStepPage extends StatelessWidget {
  const ReportStepPage({
    super.key,
    required this.appBar,
    required this.children,
    required this.button,
    this.top,
    this.aside,
  });

  final PreferredSizeWidget appBar;
  final Widget? top;

  /// Laptop: a column on the right, with the button under it.
  final List<Widget>? aside;
  final List<Widget> children;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final aside = this.aside;
    if (aside != null && screenSizeOf(context) == ScreenSize.expanded) {
      return Scaffold(
        appBar: appBar,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _pages()),
            SizedBox(
              width: 400,
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: aside,
                      ),
                    ),
                    Padding(padding: const EdgeInsets.all(16), child: button),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: appBar,
      body: _pages(),
      bottomNavigationBar: EditorBottomBar(child: button),
    );
  }

  Widget _pages() => Column(
    children: [
      ?top,
      Expanded(
        child: SingleChildScrollView(
          child: ResponsiveCenter(
            maxWidth: 620,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.help});

  final String text;
  final String? help;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        if (help != null)
          Text(
            help!,
            style: TextStyle(
              fontSize: 12.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    ),
  );
}

/// The choices on a white band, edge to edge (as in the pull-up sheets).
class _Options extends StatelessWidget {
  const _Options({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: Border(bottom: BorderSide(color: scheme.outline, width: 0.8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

Widget _ownWords(
  TextEditingController c,
  String hint, {
  required ValueChanged<String> onChanged,
}) => Padding(
  padding: const EdgeInsets.fromLTRB(54, 0, 20, 12),
  child: TextField(
    controller: c,
    autofocus: c.text.isEmpty,
    maxLength: ReportReasons.maxLength,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: TextInputAction.done,
    decoration: InputDecoration(hintText: hint),
    onChanged: onChanged,
  ),
);

// ---------- Step 2: how it ended ----------

/// "How it ended" (mockup RP3): full time, abandoned, a team that didn't
/// turn up, or a walkover, with the team, the reason and the minute.
class EndingFields extends StatefulWidget {
  const EndingFields({
    super.key,
    required this.fixture,
    required this.end,
    required this.minPlayers,
    required this.onChanged,
  });

  final Fixture fixture;
  final ReportEnd end;
  final int minPlayers;
  final ValueChanged<ReportEnd> onChanged;

  @override
  State<EndingFields> createState() => _EndingFieldsState();
}

class _EndingFieldsState extends State<EndingFields> {
  late final _reason = TextEditingController();
  late final _minute = TextEditingController();
  late bool _typed;

  List<String> get _reasons =>
      endingReasons(widget.end.ending, minPlayers: widget.minPlayers);

  @override
  void initState() {
    super.initState();
    final r = widget.end.reason;
    _typed = r != null && !_reasons.contains(r);
    if (_typed) _reason.text = r!;
    _minute.text = '${widget.end.minute ?? ''}';
  }

  @override
  void dispose() {
    _reason.dispose();
    _minute.dispose();
    super.dispose();
  }

  void _ending(MatchEnding e) {
    if (e == widget.end.ending) return;
    final next = widget.end.withEnding(e);
    _typed = false;
    _reason.clear();
    _minute.text = '${next.minute ?? ''}';
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final end = widget.end;
    final f = widget.fixture;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Options(
          children: [
            for (final e in MatchEnding.values)
              OptionRow(
                title: e.label,
                help: e.help,
                selected: end.ending == e,
                onTap: () => _ending(e),
              ),
          ],
        ),
        if (end.ending.asksTeam) ...[
          const _Heading('Which team?'),
          _Options(
            children: [
              for (final (id, name) in [
                (f.home.id, f.home.name),
                (f.away.id, f.away.name),
                if (end.ending == MatchEnding.noShow)
                  (ReportEnd.bothTeams, 'Both teams'),
              ])
                OptionRow(
                  title: name,
                  selected: end.teamId == id,
                  onTap: () => widget.onChanged(end.copyWith(teamId: id)),
                ),
            ],
          ),
        ],
        if (!end.finished) ...[
          _Heading(
            end.ending == MatchEnding.abandoned
                ? 'Why was it stopped?'
                : 'Why?',
          ),
          _Options(
            children: [
              for (final r in _reasons)
                OptionRow(
                  title: r,
                  selected: !_typed && end.reason == r,
                  onTap: () {
                    _typed = false;
                    widget.onChanged(end.copyWith(reason: r));
                  },
                ),
              OptionRow(
                title: 'Type your own',
                selected: _typed,
                onTap: () {
                  _typed = true;
                  widget.onChanged(end.copyWith(reason: _reason.text));
                },
              ),
              if (_typed)
                _ownWords(
                  _reason,
                  'A few words',
                  onChanged: (t) => widget.onChanged(end.copyWith(reason: t)),
                ),
            ],
          ),
        ],
        if (end.ending.asksMinute) ...[
          const _Heading('Minute it stopped'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 112,
                child: Semantics(
                  label: 'Minute it stopped',
                  child: TextField(
                    controller: _minute,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                    onChanged: (t) =>
                        widget.onChanged(end.withMinute(int.tryParse(t))),
                  ),
                ),
              ),
            ),
          ),
        ],
        if (!end.finished)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text(
              end.teamId == ReportEnd.bothTeams
                  ? 'The FA decides the result.'
                  : 'The FA decides the result. The usual award is 3–0 to the '
                        'other team.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

// ---------- Cup: after 90 minutes, and penalties ----------

/// "Level after 90 minutes": extra time, penalties, or neither.
Future<AfterNinety?> showAfterNinetySheet(
  BuildContext context, {
  required int minutes,
  AfterNinety? selected,
}) => showModalBottomSheet<AfterNinety>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            'Level after $minutes minutes. What came next?',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
        for (final a in AfterNinety.values)
          OptionRow(
            title: a.label,
            selected: a == selected,
            onTap: () => Navigator.of(context).pop(a),
          ),
        const SizedBox(height: 16),
      ],
    ),
  ),
);

/// The shoot-out, kick by kick (mockup RP3).
class PenaltyFields extends StatelessWidget {
  const PenaltyFields({
    super.key,
    required this.fixture,
    required this.end,
    required this.onChanged,
  });

  final Fixture fixture;
  final ReportEnd end;
  final ValueChanged<ReportEnd> onChanged;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    final s = Shootout(end.kicks, awayFirst: end.awayKicksFirst);
    final won = s.homeWon;
    final h = s.score(home: true), a = s.score(home: false);
    final next = s.homeIsNext ? f.home : f.away;

    Widget team(bool home) {
      final kicks = s.of(home: home);
      final side = home ? f.home : f.away;
      return Semantics(
        label: '${side.name}: ${s.score(home: home)} scored',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Row(
            children: [
              FixtureCrest(side: side, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < 5 || i < kicks.length; i++)
                      _KickDot(i < kicks.length ? kicks[i] : null),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${s.score(home: home)}',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        team(true),
        team(false),
        _Heading(
          won == null
              ? 'Kick ${s.round}: ${next.name}'
              : '${(won ? f.home : f.away).name} win '
                    '${won ? '$h–$a' : '$a–$h'} on penalties',
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: end.kicks.isEmpty
                ? TextButton(
                    onPressed: () => onChanged(
                      end.copyWith(awayKicksFirst: !end.awayKicksFirst),
                    ),
                    child: Text(
                      '${(end.awayKicksFirst ? f.home : f.away).name} kicked '
                      'first',
                    ),
                  )
                : TextButton(
                    onPressed: () => onChanged(
                      end.copyWith(
                        kicks: end.kicks.sublist(0, end.kicks.length - 1),
                      ),
                    ),
                    child: const Text('Undo last kick'),
                  ),
          ),
        ),
      ],
    );
  }
}

class _KickDot extends StatelessWidget {
  const _KickDot(this.scored);

  final bool? scored;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: switch (scored) {
        null => null,
        true => AppColors.ghanaGreen,
        false => AppColors.cardRed,
      },
      border: scored == null
          ? Border.all(color: Theme.of(context).colorScheme.outline, width: 2)
          : null,
    ),
    child: scored == null
        ? null
        : Icon(
            scored! ? Icons.check_rounded : Icons.close_rounded,
            size: 18,
            color: Colors.white,
          ),
  );
}

/// Scored / Missed under the thumb.
class KickButtons extends StatelessWidget {
  const KickButtons({super.key, required this.onKick});

  final ValueChanged<bool> onKick;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (scored, label, colour) in const [
        (true, 'Scored', AppColors.ghanaGreen),
        (false, 'Missed', AppColors.cardRed),
      ]) ...[
        if (!scored) const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            onPressed: () => onKick(scored),
            style: FilledButton.styleFrom(
              backgroundColor: colour,
              foregroundColor: Colors.white,
            ),
            child: OneLine(Text(label)),
          ),
        ),
      ],
    ],
  );
}

// ---------- Step 3: notes and check ----------

/// What is right (green tick) and what is missing (red !).
class CheckLines extends StatelessWidget {
  const CheckLines({super.key, required this.checks, this.onFix});

  final List<ReportCheck> checks;

  /// A tap on a red line that is put right on the timeline.
  final VoidCallback? onFix;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final c in checks)
          InkWell(
            onTap: c.ok || c.isHere ? null : onFix,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    c.ok ? Icons.check_rounded : Icons.priority_high_rounded,
                    size: 20,
                    color: c.ok
                        ? (dark
                              ? AppColors.darkApprovedText
                              : AppColors.greenInk)
                        : scheme.error,
                    semanticLabel: c.ok ? 'Right' : 'To do',
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      c.text,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        fontWeight: c.ok ? FontWeight.w400 : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The last look, the times, the incidents and the notes (mockup RP4).
class CheckFields extends StatefulWidget {
  const CheckFields({
    super.key,
    required this.fixture,
    required this.end,
    required this.checks,
    required this.onChanged,
    this.onFix,
  });

  final Fixture fixture;
  final ReportEnd end;
  final List<ReportCheck> checks;
  final ValueChanged<ReportEnd> onChanged;

  /// A tap on a red line: to the timeline.
  final VoidCallback? onFix;

  @override
  State<CheckFields> createState() => _CheckFieldsState();
}

class _CheckFieldsState extends State<CheckFields> {
  late final _own = TextEditingController(text: widget.end.ownIncident ?? '');
  late final _notes = TextEditingController(text: widget.end.notes);

  @override
  void dispose() {
    _own.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _time(ReportTime t) async {
    final day = widget.fixture.kickoffAt!.toLocal();
    final now = widget.end.times[t]?.toLocal();
    final picked = await showTimePicker(
      context: context,
      helpText: t == ReportTime.halfTime
          ? 'Half-time: the first half ended'
          : t.label,
      initialTime: TimeOfDay.fromDateTime(
        now ??
            day.add(switch (t) {
              ReportTime.kickOff => Duration.zero,
              ReportTime.halfTime => Duration(
                minutes: MatchClock.of(widget.fixture).half,
              ),
              ReportTime.secondHalf => const Duration(minutes: 60),
              ReportTime.finalWhistle => Duration(
                minutes: MatchClock.of(widget.fixture).last + 20,
              ),
            }),
      ),
    );
    if (picked == null || !mounted) return;
    widget.onChanged(
      widget.end.copyWith(
        times: {
          ...widget.end.times,
          t: DateTime(day.year, day.month, day.day, picked.hour, picked.minute),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final end = widget.end;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Heading('Check'),
        CheckLines(checks: widget.checks, onFix: widget.onFix),
        if (end.ending != MatchEnding.noShow) ...[
          const _Heading('Times'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                // Two and two: four in a row are too narrow on a phone
                for (final (i, pair) in const [
                  (ReportTime.kickOff, ReportTime.halfTime),
                  (ReportTime.secondHalf, ReportTime.finalWhistle),
                ].indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final t in [pair.$1, pair.$2]) ...[
                        if (t == pair.$2) const SizedBox(width: 8),
                        Expanded(
                          child: _TimeBox(
                            label: t.label,
                            time: end.times[t],
                            onTap: () => _time(t),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        const _Heading('Incidents', help: 'Only the FA sees these.'),
        _Options(
          children: [
            for (final i in ReportReasons.incidents)
              OptionRow(
                title: i,
                square: true,
                selected: end.incidents.contains(i),
                onTap: () => widget.onChanged(
                  end.copyWith(
                    incidents: end.incidents.contains(i)
                        ? ([...end.incidents]..remove(i))
                        : [...end.incidents, i],
                  ),
                ),
              ),
            OptionRow(
              title: 'Type your own',
              square: true,
              selected: end.ownIncident != null,
              onTap: () => widget.onChanged(
                end.withOwnIncident(end.ownIncident == null ? _own.text : null),
              ),
            ),
            if (end.ownIncident != null)
              _ownWords(
                _own,
                'A few words',
                onChanged: (t) => widget.onChanged(end.withOwnIncident(t)),
              ),
          ],
        ),
        const _Heading('Notes for the FA'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _notes,
            minLines: 4,
            maxLines: 10,
            maxLength: ReportReasons.maxNotes,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Anything the FA should know',
            ),
            onChanged: (t) => widget.onChanged(end.copyWith(notes: t)),
          ),
        ),
      ],
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({
    required this.label,
    required this.time,
    required this.onTap,
  });

  final String label;
  final DateTime? time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = this.time;
    final radius = BorderRadius.circular(12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OneLine(
          Text(
            label,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 4),
        Material(
          color: scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: scheme.outline),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              child: OneLine(
                Text(
                  time == null ? 'Set time' : formatTime(time),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: time == null ? scheme.primary : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
