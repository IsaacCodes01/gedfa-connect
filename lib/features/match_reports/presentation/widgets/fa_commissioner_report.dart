import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/fa_match_day.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/group_photos/domain/group_photo.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_facts.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_outcome.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sent_steps.dart';
import 'package:gedfa_connect/features/notifications/data/reminder_repository.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// Does this match have a commissioner's report: one was sent, or one is
/// owed (the switch was on at kick-off, and there is a commissioner, or a
/// referee alone)?
/// Null = not known yet.
final hasCommissionerReportProvider = Provider.autoDispose
    .family<bool?, Fixture>((ref, f) {
      final sent = ref.watch(sentCommissionerReportProvider(f.id));
      if (sent.value != null) return true;
      final settings = ref.watch(leagueSettingsProvider);
      final officials = ref.watch(matchOfficialsProvider(f.id));
      if ((!sent.hasValue && !sent.hasError) ||
          (!settings.hasValue && !settings.hasError) ||
          (!officials.hasValue && !officials.hasError)) {
        return null;
      }
      final kickoff = f.kickoffAt;
      return kickoff != null &&
          (settings.value?.asksCommissionerReport(f.category, kickoff) ??
              false) &&
          officials.value?.commissionerDuty != null;
    });

/// The FA reads the commissioner's report (4d5, mockups CR5 A and FM5):
/// what went wrong on top, then the nine sections. Mark as read closes it;
/// or it goes back to the commissioner with a reason. The writer can do
/// neither with their own.
class CommissionerReading extends ConsumerStatefulWidget {
  const CommissionerReading({
    super.key,
    required this.fixture,
    this.appBar,
    this.heading = false,
  });

  final Fixture fixture;

  /// Null on a laptop, where it stands beside the referee's.
  final PreferredSizeWidget? appBar;
  final bool heading;

  @override
  ConsumerState<CommissionerReading> createState() =>
      _CommissionerReadingState();
}

class _CommissionerReadingState extends ConsumerState<CommissionerReading> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(String uid) task) async {
    final uid = ref.read(appUserProvider).value?.uid;
    if (uid == null || _busy) return;
    setState(() => _busy = true);
    try {
      await task(uid);
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markRead() {
    final name =
        (ref.read(appUserProvider).value?.displayName ??
                ref.read(currentUserProvider).value?.displayName ??
                '')
            .trim();
    return _run(
      (uid) => ref
          .read(commissionerReportRepositoryProvider)
          .markRead(
            widget.fixture.id,
            by: uid,
            byName: name.isEmpty ? 'FA' : name,
          ),
    );
  }

  Future<void> _sendBack(SentCommissionerReport sent) async {
    final reason = await showTextSheet(
      context,
      icon: Icons.reply_rounded,
      title: 'Send it back',
      subtitle: 'To ${sent.writerName}, commissioner',
      tone: AccentTone.gold,
      label: 'What should be corrected?',
      minLength: 3,
      maxLength: 300,
      action: 'Send back',
    );
    if (reason == null || !mounted) return;
    await _run(
      (uid) => ref
          .read(commissionerReportRepositoryProvider)
          .sendBack(widget.fixture.id, reason: reason.trim(), by: uid),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.fixture;
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    ref.watch(currentUserProvider); // kept ready for Mark as read
    final read = ref.watch(sentCommissionerReportProvider(f.id));
    final sent = read.value;
    if (sent == null) {
      return Scaffold(
        appBar: widget.appBar,
        body: read.hasError
            ? ErrorView(
                message: appErrorMessage(read.error!),
                onRetry: () =>
                    ref.invalidate(sentCommissionerReportProvider(f.id)),
              )
            : !read.hasValue
            ? const LoadingView(message: 'Opening the report…')
            : _NotSent(fixture: f),
      );
    }
    final facts = ref.watch(commissionerFactsProvider(f.id));
    final own = sent.writerId == uid;
    return Scaffold(
      appBar: widget.appBar,
      body: SingleChildScrollView(
        child: ResponsiveCenter(
          maxWidth: 620,
          child: _Answers(
            fixture: f,
            sent: sent,
            own: own,
            facts: facts,
            heading: widget.heading,
          ),
        ),
      ),
      bottomNavigationBar: EditorBottomBar(
        child: _dock(context, sent, own: own),
      ),
    );
  }

  Widget _dock(
    BuildContext context,
    SentCommissionerReport sent, {
    required bool own,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (sent.isRead) {
      return _DockNote(
        icon: Icons.check_rounded,
        tone: AccentTone.green,
        bold: 'Read',
        text: [
          if (sent.readByName case final by?) ' by $by',
          if (sent.readAt case final at?) ', ${sentWhen(at)}',
        ].join(),
      );
    }
    if (sent.isReturned) {
      return _DockNote(
        icon: Icons.reply_rounded,
        text:
            'Sent back to ${own ? 'you' : sent.writerName}. It comes back '
            'here when it is corrected.',
      );
    }
    if (own) {
      return const _DockNote(
        icon: Icons.lock_outline_rounded,
        text: 'You wrote this one, so another FA official marks it as read.',
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BusyButton(
          label: 'Mark as read',
          busyLabel: 'Saving…',
          busy: _busy,
          onPressed: _markRead,
        ),
        TextButton(
          onPressed: _busy ? null : () => _sendBack(sent),
          style: TextButton.styleFrom(
            minimumSize: const Size.fromHeight(44),
            foregroundColor: scheme.primary,
          ),
          child: const Text('Send it back to correct'),
        ),
      ],
    );
  }
}

/// Where the buttons were: what happened to the report.
class _DockNote extends StatelessWidget {
  const _DockNote({
    required this.icon,
    required this.text,
    this.bold = '',
    this.tone = AccentTone.grey,
  });

  final IconData icon;
  final String bold;
  final String text;
  final AccentTone tone;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = tone.foreground(dark);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.background(dark),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: bold,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: text),
                ],
              ),
              style: TextStyle(fontSize: 12.5, height: 1.45, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nothing has come yet: from whom, and until when; or late (4d6).
class _NotSent extends ConsumerWidget {
  const _NotSent({required this.fixture});

  final Fixture fixture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = ref
        .watch(matchOfficialsProvider(fixture.id))
        .value
        ?.commissionerDuty;
    if (who != null) {
      final duty = ReportDuty.commissioner(
        fixture,
        who.person,
        place: who.place,
      );
      if (duty.isLate(ref.watch(minuteProvider))) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ResponsiveCenter(
            maxWidth: 620,
            child: DashboardCard(
              padding: const EdgeInsets.all(16),
              child: LateCommissioner(duty),
            ),
          ),
        );
      }
    }
    return EmptyView(
      icon: Icons.fact_check_outlined,
      title: 'Waiting for the report',
      message:
          '${who == null ? 'The commissioner' : '${who.person.name}, ${who.place.label.toLowerCase()},'} '
          'has until ${sentWhen(SentReport.dueAt(fixture))}.',
    );
  }
}

/// "The report is late, 2 h", with Call and Remind (mockup CR5, late).
class LateCommissioner extends ConsumerWidget {
  const LateCommissioner(this.duty, {super.key});

  final ReportDuty duty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(minuteProvider);
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final own = duty.person.uid == uid;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = AccentTone.red.foreground(dark);
    // "2 h late" → "2 h"
    final much = duty.left(now).replaceFirst(' late', '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AccentTone.red.background(dark),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.schedule_rounded, size: 20, color: ink),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'The report is late, $much\n',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(
                        text:
                            '${own ? 'You are the ${duty.place.label.toLowerCase()}' : '${duty.person.name}, ${duty.place.label.toLowerCase()}'}. '
                            'It was due ${duty.dueText}.',
                      ),
                    ],
                  ),
                  style: TextStyle(fontSize: 13, height: 1.45, color: ink),
                ),
              ),
            ],
          ),
        ),
        // Nobody calls or reminds themselves
        if (!own) ...[
          const SizedBox(height: 12),
          CallAndRemind(
            stacked: true,
            call: CallOfficial(
              official: duty.person,
              label: 'Call the commissioner',
              late: true,
            ),
            kind: ReminderRepository.reportKind(duty),
            reminderKey: ReminderRepository.reportKey(
              duty.fixture.id,
              duty.person.uid,
            ),
            who: duty.person.name,
            byApp: duty.dueAt,
            send: () => ref.read(reminderRepositoryProvider).remindReport(duty),
          ),
        ],
      ],
    );
  }
}

class _Answers extends ConsumerWidget {
  const _Answers({
    required this.fixture,
    required this.sent,
    required this.own,
    required this.facts,
    required this.heading,
  });

  final Fixture fixture;
  final SentCommissionerReport sent;
  final bool own;
  final CommissionerFacts? facts;
  final bool heading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = sent.form(fixture);
    final late_ = sent.isLate(
      fixture,
      finalWhistle: facts?.refereeReport?.end.times[ReportTime.finalWhistle],
    );
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading) const _Heading("The commissioner's report", top: 16),
        Padding(
          padding: EdgeInsets.fromLTRB(20, heading ? 0 : 14, 20, 0),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: late_ ? 'Sent late. ' : 'Signed ',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: late_
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                TextSpan(
                  text:
                      '${late_ ? 'Signed ' : ''}${sentWhen(sent.signedAt)} by '
                      '${own ? 'you, ' : ''}${sent.writerName}.'
                      '${own ? ' Written by an FA official.' : ''}'
                      '${sent.place == OfficialPlace.referee ? ' The referee wrote it: there was no commissioner.' : ''}',
                ),
              ],
            ),
            style: TextStyle(fontSize: 12.5, height: 1.45, color: muted),
          ),
        ),
        const _Heading('Look at these first', top: 12),
        _Lines([for (final l in form.lookFirst) _Row(l)]),
        for (final s in ReportSection.values) ...[
          _Heading('${s.number}. ${s.title}'),
          _Lines(
            s == ReportSection.players
                ? _players(ref)
                : switch (form.rest(s)) {
                    [] => const [_Above()],
                    final rest => [for (final l in rest) _Row(l)],
                  },
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  /// What Check players found: worked out from it, not in the report.
  List<Widget> _players(WidgetRef ref) {
    final facts = this.facts;
    if (facts == null || facts.failed) {
      return [
        LoadProblemLine(
          title: "The players check didn't open",
          onRetry: () => relistenMatch(ref, fixture),
        ),
      ];
    }
    return [
      for (final side in [fixture.home, fixture.away])
        _Row(
          facts.checkRead(
            side,
            photos: ref
                .watch(groupPhotoAsksProvider)
                .value
                ?.where((a) => a.id == GroupPhotoAsk.idOf(fixture.id, side.id))
                .firstOrNull
                ?.sent,
          ),
        ),
    ];
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.top = 20});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, top, 20, 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// The white rows of one section, with a thin line around each.
class _Lines extends StatelessWidget {
  const _Lines(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final line = BorderSide(color: scheme.outline);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed)
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(
                top: i == 0 ? line : BorderSide.none,
                bottom: line,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: row,
            ),
          ),
      ],
    );
  }
}

class _Above extends StatelessWidget {
  const _Above();

  @override
  Widget build(BuildContext context) => Text(
    'All of it is above',
    style: TextStyle(
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.line);

  final ReadLine line;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final gold = AccentTone.gold.foreground(dark);
    final value = Text(
      line.value,
      textAlign: line.title.isEmpty ? TextAlign.start : TextAlign.end,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: switch (line.tone) {
          null => null,
          AnswerTone.good => AccentTone.green.foreground(dark),
          AnswerTone.fair => gold,
          AnswerTone.bad => AccentTone.red.foreground(dark),
        },
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (line.title.isEmpty && line.value.isNotEmpty)
          value
        else if (line.title.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(line.title, style: const TextStyle(fontSize: 13.5)),
                    if (line.help case final help?)
                      Text(help, style: TextStyle(fontSize: 12, color: muted)),
                  ],
                ),
              ),
              if (line.value.isNotEmpty) ...[
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 170),
                  child: value,
                ),
              ],
            ],
          ),
        if (line.note.isNotEmpty)
          Text.rich(
            TextSpan(
              children: [
                for (final (text, warn) in line.note)
                  TextSpan(
                    text: text,
                    style: warn
                        ? TextStyle(fontWeight: FontWeight.w600, color: gold)
                        : null,
                  ),
              ],
            ),
            style: const TextStyle(fontSize: 13, height: 1.45),
          ),
      ],
    );
  }
}

/// For the FA on Match details, under the referee's report: the
/// commissioner's, where the match has one.
class FaCommissionerCard extends ConsumerWidget {
  const FaCommissionerCard({
    super.key,
    required this.fixture,
    required this.now,
  });

  final Fixture fixture;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    if (!f.isScheduled || (f.result == null && !f.isPlayed(now))) {
      return const SizedBox.shrink();
    }
    final has = ref.watch(hasCommissionerReportProvider(f)) ?? false;
    if (!has) return const SizedBox.shrink();
    final read = ref.watch(sentCommissionerReportProvider(f.id));
    final sent = read.value;
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final who = ref.watch(matchOfficialsProvider(f.id)).value?.commissionerDuty;
    final waiting = sent != null && sent.isWaiting && sent.writerId != uid;
    final duty = who == null
        ? null
        : ReportDuty.commissioner(f, who.person, place: who.place);
    final late_ = sent == null && read.hasValue && (duty?.isLate(now) ?? false);
    const label = OneLine(Text("Read the commissioner's report"));
    void open() =>
        context.open(Routes.adminReportReview(f.id, commissioner: true));
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: DashboardCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "The commissioner's report",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: late_ ? 12 : 4),
            if (late_)
              LateCommissioner(duty!)
            else if (sent == null && read.hasError)
              LoadProblemLine(
                title: "The report didn't open",
                onRetry: () =>
                    ref.invalidate(sentCommissionerReportProvider(f.id)),
              )
            else
              Text(
                switch (sent) {
                  null =>
                    '${who?.person.name ?? 'The commissioner'} has until '
                        '${sentWhen(SentReport.dueAt(f))}.',
                  SentCommissionerReport(isReturned: true) =>
                    'Sent back to ${sent.writerName}: '
                        '"${sent.returnReason}"',
                  SentCommissionerReport(isRead: true) => [
                    'Read by ${sent.readByName ?? 'the FA'}',
                    if (sent.readAt case final at?) sentWhen(at),
                  ].join(', '),
                  _ =>
                    'Signed ${sentWhen(sent.signedAt)} by '
                        '${sent.writerId == uid ? 'you. Another FA official marks it as read.' : '${sent.writerName}. Nobody has read it yet.'}',
                },
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            if (sent != null) ...[
              const SizedBox(height: 12),
              FilledButton(
                style: waiting ? null : softButtonStyle(context),
                onPressed: open,
                child: label,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
