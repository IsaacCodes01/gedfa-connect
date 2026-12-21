import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/screening/domain/screening_day.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/more_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';
import 'package:go_router/go_router.dart';

const _monthCaps = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MAY',
  'JUN',
  'JUL',
  'AUG',
  'SEP',
  'OCT',
  'NOV',
  'DEC',
];

/// FA › More › Juvenile screening (2.14b, board J3).
///
/// Top: the coming screening days, each with how many children wait in
/// its age groups across the district. Below: a form to add a day.
/// "Save and announce" saves the day AND publishes an announcement to
/// Juvenile teams, which also puts the blue card on their Squad tab.
class FaScreeningDaysScreen extends ConsumerStatefulWidget {
  const FaScreeningDaysScreen({super.key, this.fromHome = false});

  /// Opened from a "Needs you" row on Home: back arrow to Home (2.12a)
  final bool fromHome;

  @override
  ConsumerState<FaScreeningDaysScreen> createState() =>
      _FaScreeningDaysScreenState();
}

class _FaScreeningDaysScreenState extends ConsumerState<FaScreeningDaysScreen> {
  final _venue = TextEditingController();
  final _note = TextEditingController();
  DateTime? _date;
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  final _groups = <AgeGroup>{};
  bool _showErrors = false;
  bool _busy = false;

  /// Redraws every 30 seconds, so "Start screening" switches on by
  /// itself at the start time.
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    _venue.dispose();
    _note.dispose();
    super.dispose();
  }

  DateTime? get _startsAt {
    final date = _date;
    if (date == null) return null;
    return DateTime(date.year, date.month, date.day, _time.hour, _time.minute);
  }

  // ---------- Pickers ----------

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today.add(const Duration(days: 7)),
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      helpText: 'Screening date',
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Start time',
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  // ---------- Save / cancel ----------

  String? get _problem {
    final startsAt = _startsAt;
    if (startsAt == null) return 'Pick the date';
    if (!startsAt.isAfter(DateTime.now())) return 'Pick a time in the future';
    if (_venue.text.trim().length < 2) return 'Enter the venue';
    if (_groups.isEmpty) return 'Choose at least one age group';
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _showErrors = true);
    final problem = _problem;
    final me = ref.read(authRepositoryProvider).currentUser;
    if (problem != null || me == null) {
      AppToast.warning(context, problem ?? 'Please sign in again.');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref
          .read(screeningRepositoryProvider)
          .create(
            startsAt: _startsAt!,
            venue: _venue.text,
            groups: _groups.toList(),
            note: _note.text,
            by: me,
          );
      if (!mounted) return;
      AppToast.success(
        context,
        'Screening day saved and announced to Juvenile teams.',
      );
      setState(() {
        _date = null;
        _time = const TimeOfDay(hour: 9, minute: 0);
        _groups.clear();
        _venue.clear();
        _note.clear();
        _showErrors = false;
      });
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(ScreeningDay day) async {
    // null = "Keep it"; otherwise the reason (may be empty)
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelDialog(day: day),
    );
    final me = ref.read(authRepositoryProvider).currentUser;
    if (reason == null || me == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(screeningRepositoryProvider)
          .cancel(day, reason: reason, by: me);
      if (mounted) AppToast.success(context, 'Screening day cancelled.');
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    final daysAsync = ref.watch(upcomingScreeningsProvider);
    final children = ref.watch(juvenilePlayersProvider).value ?? const [];

    final waiting = [
      for (final p in children)
        if (p.isWaitingForScreening) p,
    ];
    int waitingFor(ScreeningDay day) =>
        waiting.where((p) => day.groups.contains(p.ageGroup)).length;

    // Back goes to More, or to Home when opened from Home (2.12a)
    final back = widget.fromHome ? Routes.adminHome : Routes.adminMore;

    return PopScope(
      canPop: !_busy && !widget.fromHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) context.go(back);
      },
      child: Scaffold(
        appBar: GedfaAppBar(
          title: 'Juvenile screening',
          subtitle: 'District FA · More',
          leading: BackButton(onPressed: () => context.go(back)),
        ),
        body: daysAsync.when(
          loading: () => const LoadingView(message: 'Loading screening days…'),
          error: (error, _) => ErrorView(
            message: appErrorMessage(error),
            onRetry: () => ref.invalidate(upcomingScreeningsProvider),
          ),
          data: (days) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              ResponsiveCenter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EnterUp(
                      index: 0,
                      child: SummaryCard(
                        colors: AppColors.violetGradient,
                        darkColors: AppColors.darkVioletGradient,
                        label: 'Waiting for screening',
                        big: waiting.length == 1
                            ? '1 player'
                            : '${waiting.length} players',
                        small: () {
                          final teams = {for (final p in waiting) p.teamId};
                          return teams.length == 1
                              ? 'from 1 team'
                              : 'from ${teams.length} teams';
                        }(),
                        facts: [
                          for (final g in AgeGroup.values)
                            (
                              '${waiting.where((p) => p.ageGroup == g).length}',
                              g.label,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle('Coming up'),
                    if (days.isEmpty)
                      const SoftCard(
                        children: [
                          ValueRow(
                            icon: Icons.event_available_rounded,
                            color: AppColors.tileViolet,
                            title: 'No screening days yet',
                            subtitle:
                                'Add one below; Juvenile teams are told '
                                'straight away.',
                          ),
                        ],
                      )
                    else
                      for (var i = 0; i < days.length; i++)
                        EnterUp(
                          index: (i + 1).clamp(1, 6),
                          child: _DayCard(
                            day: days[i],
                            waiting: waitingFor(days[i]),
                            enabled: !_busy,
                            onCancel: () => _cancel(days[i]),
                            // Board J4: one child after another (2.14c)
                            onStart: () => context.open(
                              Routes.adminScreeningDay(days[i].id),
                            ),
                          ),
                        ),
                    const SizedBox(height: 18),
                    const SectionTitle('Add a screening day'),
                    _form(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form() {
    final scheme = Theme.of(context).colorScheme;
    final date = _date;
    final timeText = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(_time, alwaysUse24HourFormat: false);

    return SoftCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _PickerField(
                      label: 'Date *',
                      value: date == null
                          ? ''
                          : '${ScreeningDay.dateTextFor(date)} ${date.year}',
                      hint: 'Pick a date',
                      icon: Icons.calendar_month_outlined,
                      errorText: _showErrors && date == null
                          ? 'Pick the date'
                          : null,
                      enabled: !_busy,
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PickerField(
                      label: 'Time *',
                      value: timeText,
                      hint: '',
                      icon: Icons.schedule_rounded,
                      enabled: !_busy,
                      onTap: _pickTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _venue,
                enabled: !_busy,
                textCapitalization: TextCapitalization.words,
                inputFormatters: [LengthLimitingTextInputFormatter(80)],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Venue *',
                  hintText: 'e.g. Apam Park',
                  errorText: _showErrors && _venue.text.trim().length < 2
                      ? 'Enter the venue'
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Age groups *',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final group in AgeGroup.values)
                    _AgeToggle(
                      label: group.label,
                      on: _groups.contains(group),
                      onTap: _busy
                          ? null
                          : () => setState(() {
                              if (!_groups.remove(group)) _groups.add(group);
                            }),
                    ),
                ],
              ),
              if (_showErrors && _groups.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    'Choose at least one age group',
                    style: TextStyle(fontSize: 12, color: scheme.error),
                  ),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                enabled: !_busy,
                maxLines: 2,
                inputFormatters: [LengthLimitingTextInputFormatter(200)],
                decoration: const InputDecoration(
                  labelText: 'What to bring (optional)',
                  hintText: 'e.g. Birth certificate and a parent or guardian',
                  helperText:
                      'Left empty, the announcement says nothing about it',
                ),
              ),
              const HintLine(
                icon: Icons.campaign_rounded,
                text:
                    'Saving publishes an announcement to Juvenile teams. '
                    'The blue card on their Squad tab disappears the day '
                    'after.',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  shape: const StadiumBorder(),
                ),
                icon: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Icon(Icons.campaign_rounded),
                label: Text(_busy ? 'Saving…' : 'Save and announce'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Cancel Sat 14 Nov?" with an optional reason that goes into the
/// cancellation announcement. Pops the reason ('' if none), or null.
class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.day});

  final ScreeningDay day;

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text('Cancel ${day.dateText}?'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'The ${day.groupsText} screening at ${day.venue} is removed '
              'and Juvenile teams get an announcement that it is cancelled.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _reason,
              autofocus: true,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(200)],
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'e.g. The park is booked for a funeral',
                helperText: 'Shown to the teams in the announcement',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Keep it'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          child: const Text('Cancel the day'),
        ),
      ],
    );
  }
}

/// One coming day: a calendar block (JAN 9 Sat), the venue, the time and
/// what to bring, the age groups, a ⋯ to cancel it, and "Start screening"
/// (greyed with its start time until then).
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.waiting,
    required this.enabled,
    required this.onCancel,
    required this.onStart,
  });

  final ScreeningDay day;
  final int waiting;
  final bool enabled;
  final VoidCallback onCancel;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final started = day.hasStarted(now);
    final today = DateUtils.isSameDay(day.startsAt.toLocal(), now);
    final pill = dark ? AppColors.darkNavPill : AppColors.navPill;
    final pillInk = dark ? AppColors.darkLink : AppColors.deepBlue;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DateBlock(day: day.startsAt.toLocal()),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            day.venue,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            [
                              day.timeText,
                              if (day.note.trim().isNotEmpty) day.note.trim(),
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final g in day.groups)
                                TonePill(g.label, PillTone.violet),
                              TonePill(
                                waiting == 1 ? '1 waiting' : '$waiting waiting',
                                PillTone.grey,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'More for this day',
                      enabled: enabled,
                      icon: Icon(
                        Icons.more_vert_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                      onSelected: (_) => onCancel(),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'cancel',
                          child: Text('Cancel this day'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (started)
                  FilledButton.tonalIcon(
                    onPressed: enabled ? onStart : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(38),
                      shape: const StadiumBorder(),
                      backgroundColor: pill,
                      foregroundColor: pillInk,
                    ),
                    icon: const Icon(Icons.fact_check_rounded, size: 16),
                    label: Text(
                      waiting == 0 ? 'Open screening' : 'Start screening',
                    ),
                  )
                else
                  // Board J3: Start screening switches on by itself at the
                  // start time (the page redraws every 30 seconds)
                  Container(
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pill,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.schedule_rounded, size: 16, color: pillInk),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            today
                                ? 'Start screening opens at ${day.timeText}'
                                : 'Opens ${day.dateText} at ${day.timeText}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: pillInk,
                            ),
                          ),
                        ),
                      ],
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

/// The calendar block: violet "JAN" over "9" and "Sat".
class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.day});

  final DateTime day;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return ExcludeSemantics(
      child: Container(
        width: 52,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: dark ? AppColors.darkCardBorder : AppColors.cardBorder,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: AppColors.tileViolet,
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                _monthCaps[day.month - 1],
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${day.day}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                _weekdays[day.weekday - 1],
                style: TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An age group pill in the form: navy when chosen (gold in dark mode).
class _AgeToggle extends StatelessWidget {
  const _AgeToggle({required this.label, required this.on, this.onTap});

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final fill = on
        ? (dark ? AppColors.ghanaGold : AppColors.navy)
        : scheme.surface;
    final ink = on ? (dark ? AppColors.navy : Colors.white) : scheme.onSurface;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: fill,
        shape: StadiumBorder(
          side: BorderSide(
            color: on
                ? fill
                : (dark ? AppColors.darkCardBorder : AppColors.cardBorder),
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A read-only field that opens a picker (date or time).
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.hint,
    required this.icon,
    required this.enabled,
    required this.onTap,
    this.errorText,
  });

  final String label;
  final String value;
  final String hint;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        isEmpty: value.isEmpty,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          errorText: errorText,
          enabled: enabled,
          suffixIcon: Icon(icon),
        ),
        child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
