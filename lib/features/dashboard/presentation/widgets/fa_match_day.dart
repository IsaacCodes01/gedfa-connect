import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/phone_call.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/data/fa_home_providers.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/match_card_parts.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/side_pager.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/notifications/data/reminder_repository.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/officials_card.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

/// The three numbers in the header on a match day (HT6): what needs the FA
/// first, in gold.
class DayNumbers extends StatelessWidget {
  const DayNumbers({super.key, required this.day});

  final List<DayMatch> day;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, right: 8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, (n, words)) in dayNumbers(day).indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: i == 0 && n > 0
                        ? AppColors.goldBg
                        : AppColors.glassWhite,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: i == 0 && n > 0
                          ? AppColors.pendingText
                          : Colors.white,
                      height: 1.25,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$n',
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            words,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// The day's matches (HT6): Division and Juvenile are pages when both
/// play; U13 | U15 | U17 pills only when more than one plays.
class DayPages extends StatelessWidget {
  const DayPages({super.key, required this.day, this.sheetsUnread = false});

  final List<DayMatch> day;
  final bool sheetsUnread;

  static int _bad(List<DayMatch> l) =>
      l.where((m) => m.stage == DayStage.needsYou).length;

  @override
  Widget build(BuildContext context) {
    Widget list(List<DayMatch> matches) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [DayMatchList(matches: matches, sheetsUnread: sheetsUnread)],
    );
    return SidePager(
      pages: [
        for (final MapEntry(key: c, value: matches) in byCompetition(
          day,
        ).entries)
          (
            label: c.label,
            dot: false,
            bad: _bad(matches),
            child: c == Competition.juvenile
                ? InnerPages(
                    pages: [
                      for (final MapEntry(key: group, value: some)
                          in byAgeGroup(matches).entries)
                        (
                          label: group,
                          dot: false,
                          bad: _bad(some),
                          child: list(some),
                        ),
                    ],
                  )
                : list(matches),
          ),
      ],
    );
  }
}

/// The matches on one card: problems on top (red, with their buttons),
/// then what is being played, ready, reported and done.
class DayMatchList extends StatelessWidget {
  const DayMatchList({
    super.key,
    required this.matches,
    this.sheetsUnread = false,
  });

  final List<DayMatch> matches;
  final bool sheetsUnread;

  @override
  Widget build(BuildContext context) {
    final bad = [
      for (final m in matches)
        if (m.stage == DayStage.needsYou) m,
    ];
    final rest = [
      for (final m in matches)
        if (m.stage != DayStage.needsYou) m,
    ];
    final line = Divider(height: 1, color: dashboardBorder(context));
    return DashboardCard(
      padding: const EdgeInsets.all(7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, m) in bad.indexed) ...[
            if (i > 0) const SizedBox(height: 4),
            _ProblemBlock(key: ValueKey(m.fixture.id), match: m),
          ],
          for (final (i, m) in rest.indexed) ...[
            if (i > 0 || bad.isNotEmpty) line,
            _DayRow(
              key: ValueKey(m.fixture.id),
              match: m,
              sheetsUnread: sheetsUnread,
            ),
          ],
        ],
      ),
    );
  }
}

String _clock(DateTime at) => formatTime(at).split(' ').first;

/// "3:00", in the same place on every row.
class _TimeCell extends StatelessWidget {
  const _TimeCell(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: MediaQuery.textScalerOf(context).scale(42),
    padding: const EdgeInsets.only(right: 6),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// One match with what is wrong with it: each problem says what, and has
/// its own buttons.
class _ProblemBlock extends ConsumerWidget {
  const _ProblemBlock({super.key, required this.match});

  final DayMatch match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = match.fixture;
    final now = ref.watch(minuteProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final minor = match.problems.every((p) => p.isMinor);
    final tone = minor ? AccentTone.gold : AccentTone.red;
    final late_ = match.problems.any((p) => p.kind == ProblemKind.reportLate);
    return Material(
      color: tone.background(dark),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => context.open(Routes.adminMatch(f.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TimeCell(late_ ? 'Late' : _clock(f.kickoffAt!)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${f.home.shortName} v ${f.away.shortName}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    for (final (i, p) in match.problems.indexed) ...[
                      if (i > 0) const SizedBox(height: 10),
                      Text(
                        p.text(now),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: (p.isMinor ? AccentTone.gold : AccentTone.red)
                              .foreground(dark),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _ProblemButtons(problem: p, match: match),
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
}

ButtonStyle _button(BuildContext context) => FilledButton.styleFrom(
  minimumSize: const Size(0, 40),
  padding: const EdgeInsets.symmetric(horizontal: 10),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
);

const _label = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);

class _ProblemButtons extends ConsumerWidget {
  const _ProblemButtons({required this.problem, required this.match});

  final MatchProblem problem;
  final DayMatch match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = problem, f = problem.fixture;
    final officials = match.officials ?? MatchOfficials(fixtureId: f.id);
    Widget appoint(OfficialPlace place, String label, IconData icon) =>
        FilledButton.icon(
          style: _button(context),
          onPressed: () => appointOfficial(context, ref, f, officials, place),
          icon: Icon(icon, size: 19),
          label: OneLine(Text(label, style: _label)),
        );
    return switch (p.kind) {
      ProblemKind.noReferee => appoint(
        OfficialPlace.referee,
        'Appoint a referee',
        Icons.person_add_rounded,
      ),
      ProblemKind.noBench => appoint(
        OfficialPlace.fourth,
        'Appoint a 4th official',
        Icons.person_add_rounded,
      ),
      ProblemKind.cantMakeIt => Row(
        children: [
          Expanded(child: CallPersonButton(person: p.person!)),
          const SizedBox(width: 8),
          Expanded(
            child: appoint(p.place!, 'Replace', Icons.swap_horiz_rounded),
          ),
        ],
      ),
      ProblemKind.lockedNoSheet => CallClubButton(team: p.team!),
      ProblemKind.noSheet => CallAndRemind(
        call: CallClubButton(team: p.team!),
        kind: NotificationKind.sheetReminder,
        reminderKey: ReminderRepository.sheetKey(f.id, p.team!.id),
        who: p.team!.name,
        send: () =>
            ref.read(reminderRepositoryProvider).remindSheet(f, p.team!),
      ),
      ProblemKind.reportLate => CallAndRemind(
        call: CallPersonButton(person: p.person!),
        kind: NotificationKind.reportReminder,
        reminderKey: ReminderRepository.reportKey(f.id, p.person!.uid),
        who: p.person!.name,
        byApp: ReportDuty(f, referee: p.person!).dueAt,
        send: () => ref
            .read(reminderRepositoryProvider)
            .remindReport(ReportDuty(f, referee: p.person!)),
      ),
    };
  }
}

/// Call and Remind side by side, and when the last reminder was. After a
/// reminder the button rests for 10 minutes ([reminderRest]).
class CallAndRemind extends ConsumerStatefulWidget {
  const CallAndRemind({
    super.key,
    required this.call,
    required this.kind,
    required this.reminderKey,
    required this.who,
    required this.send,
    this.byApp,
    this.stacked = false,
  });

  final Widget call;
  final NotificationKind kind;
  final String reminderKey;
  final String who;
  final Future<void> Function() send;
  final DateTime? byApp;

  /// Call as the big button, Remind small under it (4d6).
  final bool stacked;

  @override
  ConsumerState<CallAndRemind> createState() => CallAndRemindState();
}

class CallAndRemindState extends ConsumerState<CallAndRemind> {
  bool _busy = false;

  Future<void> _remind() async {
    setState(() => _busy = true);
    try {
      await widget.send();
      if (mounted) {
        AppToast.success(context, '${widget.who} has a note in the bell.');
      }
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(remindersProvider(widget.kind));
    final last = read.value?[widget.reminderKey];
    var now = ref.watch(minuteProvider);
    // The clock here moves once a minute: a reminder just sent isn't in
    // the future
    if (last != null && last.isAfter(now)) now = last;
    final resting = isResting(last, now);
    final scheme = Theme.of(context).colorScheme;
    final label = _busy
        ? 'Sending…'
        : resting
        ? 'Reminded'
        : 'Remind';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.stacked) ...[
          widget.call,
          const SizedBox(height: 4),
          TextButton(
            onPressed: resting || _busy ? null : _remind,
            child: Text(label),
          ),
        ] else
          Row(
            children: [
              Expanded(child: widget.call),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: _button(context).copyWith(
                    // Resting: it still reads as done, not as switched off
                    backgroundColor: resting
                        ? WidgetStatePropertyAll(scheme.primary)
                        : null,
                    foregroundColor: resting
                        ? WidgetStatePropertyAll(scheme.onPrimary)
                        : null,
                    iconColor: resting
                        ? WidgetStatePropertyAll(scheme.onPrimary)
                        : null,
                  ),
                  onPressed: resting || _busy ? null : _remind,
                  icon: Icon(
                    resting
                        ? Icons.task_alt_rounded
                        : Icons.notifications_active_rounded,
                    size: 19,
                  ),
                  label: OneLine(Text(label, style: _label)),
                ),
              ),
            ],
          ),
        const SizedBox(height: 7),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                Icons.schedule_rounded,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                read.hasError
                    ? "Can't see the last reminder right now"
                    : reminderLine(last, now, byApp: widget.byApp),
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Call: straight from the tap (iPhone Safari asks for that); where there
/// is no phone, the number shows.
class CallButton extends StatelessWidget {
  const CallButton({
    super.key,
    required this.name,
    required this.phone,
    required this.noPhone,
    this.small = false,
  });

  final String name;
  final String? phone;

  /// What to say when there is no number.
  final String noPhone;

  /// At the end of a "Needs you" row.
  final bool small;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    style: small
        ? FilledButton.styleFrom(
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          )
        : _button(context),
    onPressed: () {
      final number = phone;
      if (number == null || number.trim().isEmpty) {
        AppToast.info(context, noPhone);
        return;
      }
      callPhone(number).then((ok) {
        if (!ok && context.mounted) {
          AppToast.info(context, 'Call $name: $number');
        }
      });
    },
    icon: const Icon(Icons.call_rounded, size: 19),
    label: const OneLine(Text('Call', style: _label)),
  );
}

class CallPersonButton extends ConsumerWidget {
  const CallPersonButton({
    super.key,
    required this.person,
    this.small = false,
    this.noPhone,
  });

  final AppointedOfficial person;

  /// Other words when there is no number.
  final String? noPhone;
  final bool small;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CallButton(
    name: person.name,
    phone: ref.watch(personPhoneProvider(person.uid)).value,
    noPhone:
        noPhone ??
        'No phone number yet. ${person.name} can add it in More › My profile.',
    small: small,
  );
}

/// A commissioner may be an FA official, whose number the app doesn't keep.
const commissionerNoPhone =
    'No phone number here. A referee can add one in More › My profile.';

class CallClubButton extends ConsumerWidget {
  const CallClubButton({super.key, required this.team});

  final FixtureSide team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = ref.watch(clubContactProvider(team.id));
    return CallButton(
      name: contact == null
          ? team.name
          : '${contact.name}, ${contact.roleText}',
      phone: contact?.phone,
      noPhone: 'No phone number for ${team.name}. See its page in Teams.',
    );
  }
}

/// A match without a problem: being played, ready, reported or done.
class _DayRow extends ConsumerWidget {
  const _DayRow({super.key, required this.match, required this.sheetsUnread});

  final DayMatch match;
  final bool sheetsUnread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = match.fixture;
    final now = ref.watch(minuteProvider);
    final playing = match.stage == DayStage.playing;
    final log = playing ? ref.watch(liveLogProvider(f.id)) : null;
    final live = log?.value;
    final score = live?.toReport(f, const {}).score();
    final result = f.result;
    final referee = match.officials?[OfficialPlace.referee];

    final (String line, Widget? end) = switch (match.stage) {
      DayStage.playing => (
        _liveLine(f, log!, now),
        liveLogPlace(match.officials) == null && live == null
            ? null
            : _SmallButton(
                'Watch',
                tonal: true,
                onTap: () => context.open(Routes.adminTimeline(f.id)),
              ),
      ),
      DayStage.ready || DayStage.needsYou => (
        match.isLocked && !sheetsUnread
            ? 'Both sheets saved'
            : [
                f.venue,
                if (referee != null) shortName(referee.name),
              ].join(' · '),
        const _Pill('Ready', AccentTone.blue),
      ),
      DayStage.reportSent => (
        'Report sent, ${scoreText(result!.score)}',
        _SmallButton(
          'Review',
          onTap: () => context.open(Routes.adminReportReview(f.id)),
        ),
      ),
      DayStage.waiting when result != null => (
        'Sent back to the referee, to correct',
        null,
      ),
      DayStage.waiting => (
        match.duty == null
            ? 'Played. No referee to report'
            : 'Waiting for the report',
        match.duty == null
            ? null
            : _Pill(match.duty!.left(now), AccentTone.grey),
      ),
      DayStage.done => (
        'Report approved, ${scoreText(result!.score)}',
        const _Pill('Done', AccentTone.green),
      ),
    };

    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.open(Routes.adminMatch(f.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 11, 8, 11),
        child: Row(
          children: [
            _TimeCell(_clock(f.kickoffAt!)),
            CrestPair(fixture: f),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${f.home.shortName} '
                    '${score == null ? 'v' : '${score.$1}–${score.$2}'} '
                    '${f.away.shortName}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    line,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (live != null)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: LiveNotFinal(),
                    ),
                ],
              ),
            ),
            if (end != null) ...[const SizedBox(width: 8), end],
          ],
        ),
      ),
    );
  }

  static String _liveLine(Fixture f, AsyncValue<LiveLog?> log, DateTime now) {
    final live = log.value;
    if (live == null) {
      return '${log.hasError
          ? "Can't read the live log"
          : log.isLoading
          ? 'Kicked off'
          : 'Nothing logged yet'} · ${f.venue}';
    }
    final minute = live.minuteAt(f, MatchClock.of(f), now);
    return '${minute == null ? live.lineAt(f, MatchClock.of(f), now) : "$minute'"}'
        ' · ${f.venue}';
  }
}

/// The two crests side by side, the second a little over the first's edge.
class CrestPair extends StatelessWidget {
  const CrestPair({super.key, required this.fixture, this.size = 30});

  final Fixture fixture;
  final double size;

  @override
  // The letters stay inside the small circles with large text too
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FixtureCrest(side: fixture.home, size: size),
        const SizedBox(width: 3),
        FixtureCrest(side: fixture.away, size: size),
      ],
    ),
  );
}

/// "● Live, not final": beside every score that comes from the live log.
class LiveNotFinal extends StatelessWidget {
  const LiveNotFinal({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AccentTone.red.background(dark),
        borderRadius: BorderRadius.circular(99),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AccentTone.red.foreground(dark),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              'Live, not final',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AccentTone.red.foreground(dark),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.tone);

  final String text;
  final AccentTone tone;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: tone.background(dark),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: tone.foreground(dark),
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton(this.label, {required this.onTap, this.tonal = false});

  final String label;
  final VoidCallback onTap;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, style: _label);
    final style = smallButton(context);
    return tonal
        ? FilledButton.tonal(style: style, onPressed: onTap, child: text)
        : FilledButton(style: style, onPressed: onTap, child: text);
  }
}
