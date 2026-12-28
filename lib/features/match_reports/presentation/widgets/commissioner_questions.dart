import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/answer_boxes.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_facts.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/player_checks/domain/player_check.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';

/// The questions of one section, under each other (mockup 4d, FM2). Every
/// answer goes to [onChanged] at once; the page saves it.
class SectionQuestions extends StatelessWidget {
  const SectionQuestions({
    super.key,
    required this.form,
    required this.section,
    required this.onChanged,
    this.ground,
  });

  final CommissionerForm form;
  final ReportSection section;
  final ValueChanged<CommissionerReport> onChanged;

  /// What the home club said about its ground; null = leave "Club says" out.
  final ({HomeGround? ground})? ground;

  CommissionerReport get _report => form.report;

  @override
  Widget build(BuildContext context) {
    final line = BorderSide(color: Theme.of(context).colorScheme.outline);
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: Border(bottom: line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final ask in form.asks(section))
            Container(
              key: ValueKey(ask),
              decoration: BoxDecoration(border: Border(top: line)),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: _question(context, ask),
            ),
        ],
      ),
    );
  }

  Widget _question(BuildContext context, Ask ask) {
    switch (ask.kind) {
      case AskKind.time:
        return _timeRow(context, ask);
      case AskKind.number:
        return _BesideRow(
          title: form.title(ask),
          child: _SmallField(
            label: form.title(ask),
            initial: '${_report.crowd ?? ''}',
            hint: '0',
            number: true,
            onChanged: (t) => onChanged(_report.withCrowd(int.tryParse(t))),
          ),
        );
      case AskKind.note:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Title(form.title(ask), help: form.help(ask)),
            _NoteRow(
              text: form.note(ask),
              ask: form.isOptional(ask) ? 'You can leave this empty' : 'Needed',
              needed: !form.isOptional(ask),
              onTap: () => _write(context, ask, _report),
            ),
          ],
        );
      case AskKind.choice:
        return _choice(context, ask);
    }
  }

  Widget _choice(BuildContext context, Ask ask) {
    final value = form.answer(ask);
    final bad = value?.isBad ?? false;
    final says = ground == null ? null : clubSays(ask, ground!.ground);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(form.title(ask), help: form.help(ask)),
        if (says != null) _ClubSays(says),
        const SizedBox(height: 8),
        _boxes(context, ask),
        if (bad && ask.isCritical)
          const _Alert(
            tone: AccentTone.red,
            icon: Icons.warning_amber_rounded,
            title:
                'GFA medical rules: the match should not start without this.',
            text: 'Tell the referee and note what happened.',
          ),
        if (bad)
          _NoteRow(
            text: form.note(ask),
            ask: 'What happened? Needed',
            needed: true,
            onTap: () => _write(context, ask, _report),
          ),
        if (ask == Ask.vehicle && value == Answer.present) ..._vehicle(context),
      ],
    );
  }

  Widget _boxes(BuildContext context, Ask ask) => AnswerBoxes<Answer>(
    question: form.title(ask),
    options: {for (final a in ask.options) a: form.label(a)},
    value: form.answer(ask),
    columns: ask == Ask.unusual ? 2 : null,
    toneOf: (a) => switch (a.tone) {
      AnswerTone.good => AccentTone.green,
      AnswerTone.fair => AccentTone.gold,
      AnswerTone.bad => AccentTone.red,
    },
    onChanged: (a) {
      final next = _report.answer(ask, a, uid: form.ratedUid(ask));
      onChanged(next);
      // Straight to the note, except where a warning has to be read first
      if (a != null && a.isBad && !ask.isCritical && next.notes[ask] == null) {
        _write(context, ask, next);
      }
    },
  );

  // ---------- The ambulance or standby vehicle ----------

  List<Widget> _vehicle(BuildContext context) => [
    const SizedBox(height: 10),
    _boxes(context, Ask.vehicleType),
    const SizedBox(height: 10),
    _timeRow(context, Ask.vehicleArrived, light: true),
    if (form.isVehicleLate)
      const _Alert(
        tone: AccentTone.gold,
        icon: Icons.schedule_rounded,
        text:
            'Arrived after the warm-up began. GFA medical rules want it there '
            'for the warm-up too.',
      ),
    const SizedBox(height: 10),
    _BesideRow(
      title: 'Number plate',
      help: 'If you can see it',
      light: true,
      child: _SmallField(
        label: 'Number plate',
        initial: _report.plate,
        hint: 'GR 1234-24',
        onChanged: (t) => onChanged(_report.withPlate(t)),
      ),
    ),
    const SizedBox(height: 4),
    _SwitchRow(
      title: 'It left during the match',
      on: _report.left,
      onChanged: (v) => onChanged(_report.withLeft(v)),
    ),
    if (_report.left) ...[
      _timeRow(context, Ask.vehicleLeft, light: true),
      _NoteRow(
        text: form.note(Ask.vehicleWhy),
        ask: 'Why did it leave? Needed',
        needed: true,
        onTap: () => _write(context, Ask.vehicleWhy, _report),
      ),
      if (!_report.notBack)
        _timeRow(context, Ask.vehicleBack, light: true)
      else
        const _BesideRow(title: 'It came back', light: true),
      _SwitchRow(
        title: "It didn't come back",
        on: _report.notBack,
        onChanged: (v) => onChanged(_report.withNotBack(v)),
      ),
    ],
  ];

  // ---------- Times and notes ----------

  Widget _timeRow(BuildContext context, Ask ask, {bool light = false}) {
    final problem = form.timeProblem(ask);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BesideRow(
          title: form.title(ask),
          help: form.help(ask),
          light: light,
          child: _TimeButton(
            label: form.title(ask),
            time: form.time(ask),
            onTap: () => _pickTime(context, ask),
          ),
        ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              problem,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _pickTime(BuildContext context, Ask ask) async {
    final kickoff = form.fixture.kickoffAt!.toLocal();
    final half = MatchClock.of(form.fixture).half;
    // Where the clock starts, so it needs little turning
    final usual = kickoff.add(
      Duration(
        minutes: switch (ask) {
          Ask.arrivedAt => -90,
          Ask.meetingAt || Ask.vehicleArrived => -60,
          Ask.halfTime || Ask.vehicleLeft => half,
          Ask.secondHalf => half + 15,
          Ask.vehicleBack => half + 30,
          _ => 0,
        },
      ),
    );
    final picked = await showTimePicker(
      context: context,
      helpText:
          '${form.title(ask)}. Kick-off was planned for ${formatTime(kickoff)}.',
      initialTime: TimeOfDay.fromDateTime(form.time(ask)?.toLocal() ?? usual),
    );
    if (picked == null) return;
    onChanged(
      _report.time(
        ask,
        DateTime(
          kickoff.year,
          kickoff.month,
          kickoff.day,
          picked.hour,
          picked.minute,
        ),
      ),
    );
  }

  Future<void> _write(
    BuildContext context,
    Ask ask,
    CommissionerReport report,
  ) async {
    final isNote = ask.kind == AskKind.note;
    final optional = form.isOptional(ask);
    final text = await showTextSheet(
      context,
      icon: Icons.edit_note_rounded,
      title: isNote ? form.title(ask) : 'What happened?',
      subtitle: isNote ? null : form.title(ask),
      label: 'Only the FA sees it',
      hint: 'A few words',
      initial: report.notes[ask] ?? '',
      minLength: optional ? 0 : CommissionerReport.minNote,
      maxLength: CommissionerReport.maxNote,
      action: 'Save',
    );
    if (text != null) onChanged(report.note(ask, text));
  }
}

// ---------- 2. Player check: filled in by itself ----------

class PlayerCheckFacts extends StatelessWidget {
  const PlayerCheckFacts({
    super.key,
    required this.facts,
    required this.onRetry,
  });

  final CommissionerFacts facts;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final f = facts.fixture;
    if (facts.failed) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: LoadProblemLine(title: 'Player check', onRetry: onRetry),
      );
    }
    final wrong = facts.mismatches;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftLine(
          icon: Icons.check_rounded,
          text: facts.isLocked
              ? 'Filled in from Check players. Nothing to answer here.'
              : 'Check players opens at ${formatTime(f.lockedViewsAt!)}. What '
                    'you find there comes here by itself.',
        ),
        if (facts.isLocked)
          for (final side in [f.home, f.away])
            if (facts.checkOf(side) case final sum)
              FactTable(
                title: side.name,
                rows: [
                  ('Matches', '${sum.matched}'),
                  ("Doesn't match", '${sum.mismatches.length}'),
                  ('Absent', '${sum.absent}'),
                  if (sum.checked < sum.total)
                    ('Not checked', '${sum.total - sum.checked}'),
                ],
                redRow: sum.mismatches.isEmpty ? null : 1,
              ),
        if (wrong.isNotEmpty) ...[
          const SizedBox(height: 12),
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              children: [
                for (final (side, line) in wrong)
                  _MismatchRow(team: side.shortName, line: line),
              ],
            ),
          ),
          const _Fine('It is recorded, and the match goes on. The FA decides.'),
        ],
      ],
    );
  }
}

class _MismatchRow extends StatelessWidget {
  const _MismatchRow({required this.team, required this.line});

  final String team;
  final CheckLine line;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final number = line.number;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: dark ? AppColors.darkNavPill : AppColors.navPill,
            child: Text(
              initialsFor(line.name),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${number == null ? '' : '$number '}${line.name}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [team, ?line.code].join(' · '),
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  "Face doesn't match the registered player",
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.error,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- "From the app" ----------

class FromTheApp extends StatelessWidget {
  const FromTheApp({super.key, required this.facts, required this.onRetry});

  final CommissionerFacts facts;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (title, rows) in facts.groups)
        FactTable(title: title, rows: rows),
      if (facts.failed)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LoadProblemLine(title: 'Team sheets', onRetry: onRetry),
        ),
      FactTable(title: 'Result', rows: facts.result),
      if (facts.reportFailed)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LoadProblemLine(
            title: "The referee's report",
            onRetry: onRetry,
          ),
        ),
      if (facts.waiting case final text?)
        SoftLine(icon: Icons.schedule_rounded, text: text),
    ],
  );
}

/// A title, then "Ground … Ojobi Park" on a soft band: filled in, not
/// asked.
class FactTable extends StatelessWidget {
  const FactTable({
    super.key,
    required this.title,
    required this.rows,
    this.redRow,
  });

  final String title;
  final List<(String, String)> rows;
  final int? redRow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportHeading(title),
        for (final (i, (label, value)) in rows.indexed)
          Container(
            decoration: BoxDecoration(
              color: dark ? AppColors.darkSoftFill : AppColors.softFill,
              border: Border(top: BorderSide(color: scheme.outline)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: i == redRow ? scheme.error : null,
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

class ReportHeading extends StatelessWidget {
  const ReportHeading(this.text, {super.key, this.size = 15});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
    child: Text(
      text,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w600),
    ),
  );
}

/// A quiet line with an icon on a soft band, edge to edge.
class SoftLine extends StatelessWidget {
  const SoftLine({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = BorderSide(color: scheme.outline);
    return Container(
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSoftFill : AppColors.softFill,
        border: Border(top: line, bottom: line),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: icon == Icons.check_rounded
                ? AccentTone.green.foreground(dark)
                : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- The small pieces ----------

class _Title extends StatelessWidget {
  const _Title(this.text, {this.help, this.light = false});

  final String text;
  final String? help;
  final bool light;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        text,
        style: TextStyle(
          fontSize: 14,
          height: 1.35,
          fontWeight: light ? FontWeight.w500 : FontWeight.w600,
        ),
      ),
      if (help != null)
        Text(
          help!,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
    ],
  );
}

/// "Club says: A standby vehicle", or "Club hasn't said".
class _ClubSays extends StatelessWidget {
  const _ClubSays(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text.rich(
        TextSpan(
          children: text.isEmpty
              ? const [TextSpan(text: "Club hasn't said")]
              : [
                  TextSpan(
                    text: 'Club says: ',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  TextSpan(text: text),
                ],
        ),
        style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
      ),
    );
  }
}

class _BesideRow extends StatelessWidget {
  const _BesideRow({
    required this.title,
    this.child,
    this.help,
    this.light = false,
  });

  final String title;
  final String? help;
  final bool light;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _Title(title, help: help, light: light),
      ),
      if (child case final child?) ...[
        const SizedBox(width: 12),
        SizedBox(width: 116, child: child),
      ],
    ],
  );
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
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
    return Semantics(
      label: label,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          foregroundColor: time == null ? scheme.primary : scheme.onSurface,
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: OneLine(
          Text(
            time == null ? 'Set time' : formatTime(time),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

/// A short box beside its question: about how many people, a number plate.
class _SmallField extends StatefulWidget {
  const _SmallField({
    required this.label,
    required this.initial,
    required this.hint,
    required this.onChanged,
    this.number = false,
  });

  final String label;
  final String initial;
  final String hint;
  final bool number;
  final ValueChanged<String> onChanged;

  @override
  State<_SmallField> createState() => _SmallFieldState();
}

class _SmallFieldState extends State<_SmallField> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: widget.label,
      child: TextField(
        controller: _text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        keyboardType: widget.number
            ? TextInputType.number
            : TextInputType.visiblePassword, // letters and numbers, no guesses
        textInputAction: TextInputAction.done,
        inputFormatters: widget.number
            ? [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ]
            : [
                TextInputFormatter.withFunction(
                  (_, next) => next.copyWith(text: next.text.toUpperCase()),
                ),
                LengthLimitingTextInputFormatter(CommissionerReport.maxPlate),
              ],
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.hint,
          hintStyle: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: scheme.onSurfaceVariant,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 13,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: scheme.outline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: scheme.primary, width: 2),
          ),
        ),
        onChanged: widget.onChanged,
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.on,
    required this.onChanged,
  });

  final String title;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!on),
      child: Row(
        children: [
          Expanded(child: _Title(title, light: true)),
          Switch(
            value: on,
            onChanged: onChanged,
            activeTrackColor: AppColors.greenInk,
            activeThumbColor: Colors.white,
          ),
        ],
      ),
    ),
  );
}

/// What was written, or what is asked for; a tap opens the sheet to write.
class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.text,
    required this.ask,
    required this.needed,
    required this.onTap,
  });

  final String? text;
  final String ask;
  final bool needed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = this.text;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text ?? ask,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: text == null && needed
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: text != null
                      ? null
                      : needed
                      ? scheme.error
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              text == null ? 'Write' : 'Change',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Alert extends StatelessWidget {
  const _Alert({
    required this.tone,
    required this.icon,
    required this.text,
    this.title,
  });

  final AccentTone tone;
  final IconData icon;
  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = tone == AccentTone.red
        ? (dark ? AppColors.darkRejectedText : AppColors.rejectedText)
        : (dark ? AppColors.darkPendingText : AppColors.pendingText);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tone.background(dark),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(
                    title!,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.45,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                Text(
                  text,
                  style: TextStyle(fontSize: 12.5, height: 1.45, color: ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Fine extends StatelessWidget {
  const _Fine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
