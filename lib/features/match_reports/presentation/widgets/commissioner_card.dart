import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_writer.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_facts.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sent_steps.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/player_checks/domain/player_check.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';

/// "You are the commissioner" on Match details (mockup 4d, CR3 B): one
/// card with the three jobs, what is done and what is left. The one to do
/// now has the big button; the others a small link.
///
/// It takes the place of the players check card (3.6b) and of the
/// commissioner's live log card (4a2).
///
/// A referee with no commissioner does these jobs too, next to their own
/// match report (4d8, mockup FM5): the same card, numbered, in order.
class CommissionerCard extends ConsumerWidget {
  const CommissionerCard({
    super.key,
    required this.fixture,
    required this.now,
    required this.isFa,
  });

  final Fixture fixture;
  final DateTime now;
  final bool isFa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final officials = ref.watch(matchOfficialsProvider(f.id)).value;
    if (uid == null ||
        officials == null ||
        !officials.doesCommissionerJobs(uid)) {
      return const SizedBox.shrink();
    }
    final alone = officials.isRefereeAlone(uid);
    // The FA may still appoint a commissioner: not said long before
    if (alone && f.isScheduled && !CommissionerForm.isOpen(f, now)) {
      return const SizedBox.shrink();
    }
    final facts =
        ref.watch(commissionerFactsProvider(f.id)) ??
        CommissionerFacts(fixture: f, officials: officials);
    final check = _check(context, facts);
    // Called off: only the check that was made, to look at
    if (!f.isScheduled && !f.lockedViewsOpen(now)) {
      return const SizedBox.shrink();
    }
    final jobs = [
      check,
      if (f.isScheduled) ...[
        _log(context, ref, officials, uid, alone: alone),
        if (alone) _matchReport(context, ref, officials, uid),
        ?_report(context, ref, officials, uid, facts, alone: alone),
      ],
    ];
    // The log can't wait; else the first that has something to do
    final main =
        jobs.where((j) => j.now && j.first).firstOrNull ??
        jobs.where((j) => j.now).firstOrNull;
    const title = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: DashboardCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  !alone
                      ? 'You are the commissioner'
                      : officials.count == 1
                      ? 'You are the only official'
                      : 'You are the referee, with no commissioner',
                  style: title,
                ),
                const SizedBox(height: 12),
                for (final (i, job) in jobs.indexed)
                  _JobRow(
                    job,
                    isMain: job == main,
                    number: alone ? i + 1 : null,
                  ),
              ],
            ),
          ),
        ),
        if (!alone && f.isScheduled && (f.result != null || f.isPlayed(now)))
          _refereesReport(context, ref, officials, title),
      ],
    );
  }

  /// "The referee's match report": to read, from the moment it is sent.
  Widget _refereesReport(
    BuildContext context,
    WidgetRef ref,
    MatchOfficials officials,
    TextStyle title,
  ) {
    final f = fixture;
    final sent = f.result == null
        ? null
        : ref.watch(sentReportProvider(f.id)).value;
    final who = officials[OfficialPlace.referee]?.name;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: DashboardCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("The referee's match report", style: title),
            const SizedBox(height: 4),
            Text(
              sent != null
                  ? '${sent.refereeName} sent it '
                        '${sentWhen(sent.sentAt ?? sent.signedAt)}. You can '
                        'read it.'
                  : f.result != null
                  ? 'It has been sent. You can read it.'
                  : who == null
                  ? 'No referee was appointed.'
                  : now.isBefore(SentReport.dueAt(f))
                  ? '$who has until ${sentWhen(SentReport.dueAt(f))}.'
                  : "$who hasn't sent it yet. It was due "
                        '${sentWhen(SentReport.dueAt(f))}.',
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (f.result != null) ...[
              const SizedBox(height: 12),
              FilledButton(
                style: softButtonStyle(context),
                onPressed: () => context.open(
                  isFa
                      ? Routes.adminRefereeReport(f.id)
                      : Routes.refereeRefereeReport(f.id),
                ),
                child: const OneLine(Text('Read it')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------- 1. Check players (3.6b) ----------

  _Job _check(BuildContext context, CommissionerFacts facts) {
    final f = fixture;
    final opens = CheckWindow.opensAt(f);
    if (opens == null || now.isBefore(opens)) {
      return _Job(
        icon: Icons.how_to_reg_outlined,
        title: 'Players check',
        detail: opens == null
            ? 'Opens 1 hour before kick-off'
            : 'Opens at ${formatTime(opens)}, when the sheets lock',
      );
    }
    final open = CheckWindow.isOpen(f, now);
    final (done, total) = facts.checked;
    final all = total > 0 && done == total;
    return _Job(
      icon: Icons.how_to_reg_outlined,
      title: 'Players check',
      detail: facts.failed
          ? "Couldn't open the sheets. Check the internet"
          : all
          ? facts.checkedText
          : open
          ? 'Open now, until ${formatTime(CheckWindow.closesAt(f)!)}. '
                '${facts.checkedText}'
          : 'Closed. ${facts.checkedText}',
      done: all,
      now: open && !all,
      action: open && !all ? 'Check players' : 'See',
      link: open && !all ? 'Check' : 'See',
      onTap: () => context.open(
        isFa ? Routes.adminMatchCheck(f.id) : Routes.refereeMatchCheck(f.id),
      ),
    );
  }

  // ---------- 2. The live log (4a2) ----------

  _Job _log(
    BuildContext context,
    WidgetRef ref,
    MatchOfficials officials,
    String uid, {
    required bool alone,
  }) {
    final f = fixture;
    final fourth = officials[OfficialPlace.fourth];
    final mine = isLiveLogger(officials, uid);
    final closed = f.result != null; // the referee has sent the report
    final may = !closed && f.lockedViewsOpen(now);
    void see() => context.open(
      isFa ? Routes.adminClosedLog(f.id) : Routes.refereeClosedLog(f.id),
    );

    Future<void> setAbsent(bool absent) async {
      try {
        await ref
            .read(officialsRepositoryProvider)
            .setFourthAbsent(f.id, absent: absent, by: uid);
      } catch (error) {
        if (context.mounted) AppToast.error(context, appErrorMessage(error));
      }
    }

    if (!mine) {
      return _Job(
        icon: Icons.schedule_rounded,
        title: 'Live log',
        detail:
            '${fourth?.name ?? 'The 4th official'}, 4th official, '
            '${closed ? 'kept' : 'keeps'} it',
        done: closed,
        link: closed
            ? 'See'
            : may
            ? 'Not here?'
            : null,
        onTap: closed
            ? see
            : !may || fourth == null
            ? null
            : () async {
                if (await _askAbsent(context, fourth.name)) {
                  await setAbsent(true);
                }
              },
      );
    }

    final open = !closed && canWriteReport(f, now);
    // Asked for only once it is open: before that there is nothing
    final synced = !open || ref.watch(liveLogWriterProvider(f.id)).isSynced;
    final online = ref.watch(isOnlineProvider).value ?? true;
    // Theirs at half-time and at full time, not from the bench
    final log = alone && open
        ? ref.watch(liveLogWriterProvider(f.id)).log
        : null;
    final finished = log?.isFinished ?? false;
    final why = alone
        ? fourth == null
              ? ''
              : "${fourth.name}, 4th official, isn't here. "
        : fourth == null
        ? 'There is no 4th official: you keep it.'
        : "${fourth.name}, 4th official, isn't here: you keep it.";
    return _Job(
      icon: Icons.schedule_rounded,
      title: 'Live log',
      detail: closed
          ? alone
                ? 'Done'
                : 'You kept it'
          : !open
          ? alone
                ? '${why}Fill it in at half-time and at full time'
                : '$why It opens at kick-off, ${formatTime(f.kickoffAt!)}'
          : !online || !synced
          ? 'No signal. What you log is safe on this phone and syncs by '
                'itself later'
          : finished
          ? 'Done'
          : alone
          ? '${why}Fill it in at half-time and at full time'
          : '$why Goals, cards, substitutions and added time',
      done: closed || finished,
      // A referee may also write the report straight from their notes
      now: open && !(alone && (finished || f.isPlayed(now))),
      // While they play; after that the check and the report are as urgent
      first: !f.isPlayed(now),
      action: 'Open the live log',
      link: closed || finished
          ? 'See'
          : open
          ? 'Open'
          : null,
      onTap: closed
          ? see
          : !open
          ? null
          : () => context.open(
              isFa ? Routes.adminLiveLog(f.id) : Routes.refereeLiveLog(f.id),
            ),
      other: may && fourth != null
          ? ('The 4th official has arrived', () => setAbsent(false))
          : null,
    );
  }

  Future<bool> _askAbsent(BuildContext context, String name) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("The 4th official isn't here?"),
          content: Text(
            'You keep the live log instead of $name. If they arrive, you can '
            'give it back.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('I keep the log'),
            ),
          ],
        ),
      ) ??
      false;

  // ---------- A referee alone: the match report (4d8) ----------

  _Job _matchReport(
    BuildContext context,
    WidgetRef ref,
    MatchOfficials officials,
    String uid,
  ) {
    final f = fixture;
    const icon = Icons.history_edu_rounded, title = 'Match report';
    if (!canWriteReport(f, now)) {
      return const _Job(icon: icon, title: title, detail: 'After the match');
    }
    void openIt() => context.open(Routes.refereeMatchReport(f.id));
    final draft = ref.watch(reportDraftProvider(f.id)).report;
    final sent = ref.watch(sentReportProvider(f.id)).value;
    if (draft?.signedAt != null) {
      final refused = ref.watch(reportSenderProvider(f.id));
      return _Job(
        icon: icon,
        title: title,
        detail: refused
            ? "GEDFA didn't take it. It is safe on this phone"
            : 'Signed. It goes to GEDFA as soon as there is signal',
        done: !refused,
        now: refused,
        action: 'See what to do',
        link: 'See',
        onTap: openIt,
      );
    }
    if (sent != null) {
      return _Job(
        icon: icon,
        title: title,
        detail: sent.isReturned
            ? 'The FA sent it back: "${sent.returnReason}"'
            : sent.isApproved
            ? 'Done. The FA has approved it'
            : 'Done',
        done: !sent.isReturned,
        now: sent.isReturned,
        action: 'Correct the report',
        link: 'See',
        onTap: openIt,
      );
    }
    final mine = isLiveLogger(officials, uid);
    final log = mine
        ? ref.watch(liveLogWriterProvider(f.id)).log
        : ref.watch(liveLogProvider(f.id)).value;
    final filled = log != null && !log.isEmpty;
    final over = f.isPlayed(now) || (log?.isFinished ?? false);
    final due = SentReport.dueAt(f);
    return _Job(
      icon: icon,
      title: title,
      detail: !over
          ? 'After the match'
          : [
              filled
                  ? 'Filled from ${mine ? 'your' : 'the'} live log'
                  : 'Fill it in from your notes',
              now.isBefore(due)
                  ? 'Send it by ${sentWhen(due)}'
                  : 'It was due ${sentWhen(due)}. You can still send it',
            ].join('. '),
      now: over,
      action: draft != null
          ? 'Continue the report'
          : filled
          ? 'Check the report'
          : 'Write the report',
      // Also while they play: a match may be abandoned
      link: 'Open',
      onTap: openIt,
    );
  }

  // ---------- 3. The report (4d3, 4d4) ----------

  /// Null where the chairman hasn't switched it on.
  _Job? _report(
    BuildContext context,
    WidgetRef ref,
    MatchOfficials? officials,
    String uid,
    CommissionerFacts facts, {
    required bool alone,
  }) {
    final f = fixture;
    final kickoff = f.kickoffAt;
    final settings = ref.watch(leagueSettingsProvider).value;
    if (kickoff == null ||
        settings == null ||
        !settings.asksCommissionerReport(f.category, kickoff)) {
      return null;
    }
    const icon = Icons.description_outlined;
    final title = alone ? "Commissioner's report" : 'Your report';
    if (!CommissionerForm.isOpen(f, now)) {
      return _Job(
        icon: icon,
        title: title,
        detail:
            'Opens 2 hours before kick-off, '
            '${formatTime(CommissionerForm.opensAt(f)!)}',
      );
    }
    void openIt() => context.open(
      isFa
          ? Routes.adminCommissionerReport(f.id)
          : Routes.refereeCommissionerReport(f.id),
    );
    final draft = ref.watch(commissionerDraftProvider(f.id)).report;
    // Asked for only when it can have been sent
    final sent = f.result != null || !now.isBefore(kickoff)
        ? ref.watch(sentCommissionerReportProvider(f.id)).value
        : null;
    if (draft?.signedAt != null) {
      final refused = ref.watch(commissionerSenderProvider(f.id));
      return _Job(
        icon: icon,
        title: title,
        detail: refused
            ? "GEDFA didn't take it. It is safe on this phone"
            : 'Signed. It goes to GEDFA as soon as there is signal',
        now: refused,
        action: 'See what to do',
        link: 'See',
        onTap: openIt,
      );
    }
    if (sent != null) {
      return _Job(
        icon: icon,
        title: title,
        detail: sent.isReturned
            ? 'The FA sent it back: "${sent.returnReason}"'
            : sent.isRead
            ? 'The FA has read it'
            : 'Sent ${sentWhen(sent.sentAt ?? sent.signedAt)}',
        done: !sent.isReturned,
        now: sent.isReturned,
        action: 'Correct the report',
        link: 'See',
        onTap: openIt,
      );
    }
    final form = CommissionerForm(
      fixture: f,
      officials: officials,
      report: draft ?? const CommissionerReport(),
      writerUid: uid,
      refereeReport: facts.refereeReport,
    );
    final due = SentReport.dueAt(
      f,
      finalWhistle: facts.refereeReport?.end.times[ReportTime.finalWhistle],
    );
    final until = !f.isPlayed(now)
        ? ''
        : now.isBefore(due)
        ? '. Send it by ${sentWhen(due)}'
        : '. It was due ${sentWhen(due)}. You can still send it';
    // A referee alone: the match report first
    final waits =
        alone &&
        !now.isBefore(kickoff) &&
        f.result == null &&
        ref.watch(reportDraftProvider(f.id)).report?.signedAt == null;
    final progress =
        '${form.sectionsDone} of ${ReportSection.counted.length} sections done';
    return _Job(
      icon: icon,
      title: title,
      detail: waits && draft == null
          ? 'Next, when the match report is sent'
          : form.isComplete
          ? form.canSend(now)
                ? '$progress. Read it and sign$until'
                : '$progress. Send it after the match'
          : draft != null
          ? '$progress$until'
          : f.isPlayed(now) && alone
          ? until.substring(2)
          : f.isPlayed(now)
          ? 'The ground, the crowd and the officials$until'
          : 'Arrivals and the pitch can go in now',
      now: !waits && (!form.isComplete || form.canSend(now)),
      action: form.isComplete
          ? 'Read and sign'
          : draft == null
          ? 'Write the report'
          : 'Continue the report',
      link: form.isComplete
          ? 'See'
          : draft == null
          ? 'Start'
          : 'Continue',
      onTap: openIt,
    );
  }
}

class _Job {
  const _Job({
    required this.icon,
    required this.title,
    required this.detail,
    this.done = false,
    this.now = false,
    this.first = false,
    this.action = '',
    this.link,
    this.onTap,
    this.other,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool done;

  /// Something to do now, and before the others.
  final bool now;
  final bool first;

  /// The words on the big button, or on the small link.
  final String action;
  final String? link;
  final VoidCallback? onTap;

  /// A second, smaller way under it.
  final (String, VoidCallback)? other;
}

class _JobRow extends StatelessWidget {
  const _JobRow(this.job, {required this.isMain, this.number});

  final _Job job;
  final bool isMain;

  /// The jobs of a referee alone go in this order; null = no numbers.
  final int? number;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final link = isMain ? null : job.link;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: number != null
                ? _StepNumber(number!, done: job.done, now: isMain)
                : job.done
                ? Icon(
                    Icons.check_rounded,
                    size: 22,
                    color: AccentTone.green.foreground(dark),
                  )
                : Icon(
                    job.icon,
                    size: 22,
                    color: job.now
                        ? AccentTone.gold.foreground(dark)
                        : scheme.onSurfaceVariant,
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  job.detail,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (link != null) ...[
            const SizedBox(width: 10),
            Text(
              link,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ],
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (link != null && job.onTap != null)
            Semantics(
              button: true,
              child: InkWell(onTap: job.onTap, child: row),
            )
          else
            row,
          if (isMain) ...[
            FilledButton(
              onPressed: job.onTap,
              child: OneLine(Text(job.action)),
            ),
            const SizedBox(height: 12),
          ],
          if (job.other case (final label, final tap)?)
            TextButton(onPressed: tap, child: Text(label)),
        ],
      ),
    );
  }
}

/// 1, 2, 3 in a circle (mockup FM5): green with a tick when it is done,
/// gold for the one to do now.
class _StepNumber extends StatelessWidget {
  const _StepNumber(this.number, {required this.done, required this.now});

  final int number;
  final bool done;
  final bool now;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tone = done
        ? AccentTone.green
        : now
        ? AccentTone.gold
        : AccentTone.grey;
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone.background(dark),
        shape: BoxShape.circle,
      ),
      child: done
          ? Icon(Icons.check_rounded, size: 16, color: tone.foreground(dark))
          : Text(
              '$number',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: tone.foreground(dark),
              ),
            ),
    );
  }
}
