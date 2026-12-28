import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/phone_call.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/loading.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_timeline.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// The small grey lines under a score: "Report with the FA", "Score
/// corrected by the FA", "3–0, awarded by the FA (Art. 33)".
class ResultLabels extends StatelessWidget {
  const ResultLabels({
    super.key,
    required this.result,
    this.colour,
    this.center = true,
  });

  final MatchResult result;
  final Color? colour;
  final bool center;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: center
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: [
      for (final line in result.labels)
        Text(
          line,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.45,
            color: colour ?? Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
    ],
  );
}

/// What happened, once the FA has approved the report (4c): the timeline,
/// who refereed and when it was approved. Before that a club sees only
/// that the report is with the FA; **nothing is asked for**, because the
/// rules would refuse it.
class MatchOutcome extends ConsumerWidget {
  const MatchOutcome({super.key, required this.fixture});

  final Fixture fixture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final result = f.result;
    if (result == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final soft = TextStyle(
      fontSize: 12.5,
      height: 1.5,
      color: scheme.onSurfaceVariant,
    );
    final Widget child;
    if (!result.isApproved) {
      child = Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'The scorers, assists, cards and substitutions appear here when the '
          'FA approves the report.',
          style: soft,
        ),
      );
    } else {
      final read = ref.watch(sentReportProvider(f.id));
      final sent = read.value;
      if (sent == null) {
        child = Padding(
          padding: const EdgeInsets.all(16),
          child: read.hasError
              ? LoadProblemLine(
                  title: "The match's story",
                  onRetry: () => ref.invalidate(sentReportProvider(f.id)),
                )
              : read.isLoading
              ? const LoadingLine(message: 'Getting what happened…')
              : Text('Nothing to show.', style: soft),
        );
      } else {
        final r = sent.report;
        final clock = MatchClock.of(f, extraTime: r.playedExtraTime);
        final by = sent.approvedAt;
        child = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: MatchTimeline(
                report: r,
                clock: clock,
                kickoff:
                    'Kick-off ${formatTime(r.end.times[ReportTime.kickOff] ?? f.kickoffAt!)}',
                periods: r.halvesBeforeStop(clock) ?? clock.edges.length,
                closing: r.end.finished ? null : r.end.ending.label,
                readOnly: true,
                subsBase: 99,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Referee ${sent.refereeName}'
                '${by == null ? '' : ' · Approved by the FA, ${formatShortDate(by)}'}',
                textAlign: TextAlign.center,
                style: soft,
              ),
            ),
          ],
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DashboardSectionTitle(title: 'What happened'),
        DashboardCard(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: child,
          ),
        ),
      ],
    );
  }
}

/// For the FA on a played match (4c): the report it waits for, to review,
/// or done; and the way to award a result.
class FaReportCard extends ConsumerWidget {
  const FaReportCard({super.key, required this.fixture, required this.now});

  final Fixture fixture;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final result = f.result;
    if (result == null && !f.isPlayed(now)) return const SizedBox.shrink();
    final appointed = ref
        .watch(matchOfficialsProvider(f.id))
        .value?[OfficialPlace.referee];
    final referee = appointed?.name;
    final due = SentReport.dueAt(f);
    final late_ = result == null && !now.isBefore(due);
    final sent = result == null
        ? null
        : ref.watch(sentReportProvider(f.id)).value;
    final (String title, String detail) = switch (sent) {
      null when result == null => (
        referee != null && late_
            ? 'The report is late'
            : 'Waiting for the report',
        referee == null
            ? 'No referee was appointed, so nobody can send one.'
            : '$referee, referee. ${late_ ? 'It was due' : 'Due'} '
                  '${_when(due)}.',
      ),
      null => ('The report', 'Getting it…'),
      SentReport(isReturned: true) => (
        'Sent back to the referee',
        '"${sent.returnReason}"',
      ),
      SentReport(isApproved: true) => (
        'Report approved',
        'By ${sent.refereeName}, referee. The clubs see the details.',
      ),
      _ => (
        sent.isLate(f) ? 'Report to review, sent late' : 'Report to review',
        'Signed ${_when(sent.signedAt)} by ${sent.refereeName}.'
            '${sent.sentAt == null || sameMinute(sent.sentAt!, sent.signedAt) ? '' : ' Arrived ${_when(sent.sentAt!)}.'}',
      ),
    };
    final toReview = sent != null && sent.status == ReportStatus.submitted;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: DashboardCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (result == null && appointed != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CallOfficial(
                  official: appointed,
                  label: 'Call the referee',
                  late: late_,
                ),
              ),
            if (toReview) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => context.open(Routes.adminReportReview(f.id)),
                child: const OneLine(Text('Review the report')),
              ),
            ],
            if (result != null) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => showAwardSheet(context, ref, f),
                child: OneLine(
                  Text(
                    result.awarded == null
                        ? 'Award a result'
                        : 'Change the awarded result',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static bool sameMinute(DateTime a, DateTime b) =>
      a.difference(b).inMinutes.abs() < 1;
  static String _when(DateTime d) => '${formatShortDate(d)}, ${formatTime(d)}';
}

/// "Call the referee" (Isaac, 25 Dec 2026), or how the number gets there.
/// The same for the commissioner (4d6).
class CallOfficial extends ConsumerWidget {
  const CallOfficial({
    super.key,
    required this.official,
    required this.label,
    required this.late,
    this.noPhone,
  });

  final AppointedOfficial official;
  final String label;
  final bool late;

  /// Other words when there is no number.
  final String? noPhone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(personPhoneProvider(official.uid));
    final phone = read.value;
    if (!read.hasValue) return const SizedBox.shrink();
    if (phone == null) {
      return Text(
        noPhone ??
            'No phone number yet. ${official.name} can add it in More › My '
                'profile.',
        style: TextStyle(
          fontSize: 12.5,
          height: 1.45,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }
    // callPhone runs straight from the tap (iPhone Safari asks for that)
    void call() {
      callPhone(phone).then((ok) {
        if (!ok && context.mounted) {
          AppToast.info(context, 'Call ${official.name}: $phone');
        }
      });
    }

    final label = OneLine(Text(this.label));
    const icon = Icon(Icons.call_rounded, size: 20);
    return late
        ? FilledButton.icon(onPressed: call, icon: icon, label: label)
        : FilledButton.tonalIcon(onPressed: call, icon: icon, label: label);
  }
}

/// The FA gives the result: an upheld protest, or a match that didn't
/// finish. 3–0 to the innocent team unless it already won by more (GFA
/// Art. 33), so that is where it starts.
Future<void> showAwardSheet(
  BuildContext context,
  WidgetRef ref,
  Fixture fixture,
) => showSlideUpSheet<void>(
  context,
  builder: (_) => _AwardFields(fixture: fixture),
);

class _AwardFields extends ConsumerStatefulWidget {
  const _AwardFields({required this.fixture});

  final Fixture fixture;

  @override
  ConsumerState<_AwardFields> createState() => _AwardFieldsState();
}

class _AwardFieldsState extends ConsumerState<_AwardFields> {
  late final MatchResult _result = widget.fixture.result!;
  late final _home = TextEditingController(
    text: '${_result.awarded?.score.home ?? ''}',
  );
  late final _away = TextEditingController(
    text: '${_result.awarded?.score.away ?? ''}',
  );
  late final _reason = TextEditingController(
    text: _result.awarded?.reason ?? 'Art. 33',
  );
  bool _busy = false;

  @override
  void dispose() {
    _home.dispose();
    _away.dispose();
    _reason.dispose();
    super.dispose();
  }

  /// 3–0 to [home]'s side; its own win stands when it was bigger.
  void _give({required bool home}) {
    final s = _result.score;
    final margin = home ? s.home - s.away : s.away - s.home;
    final keep = _result.ending != 'noShow' && margin > 3;
    setState(() {
      _home.text = '${keep ? s.home : (home ? 3 : 0)}';
      _away.text = '${keep ? s.away : (home ? 0 : 3)}';
    });
  }

  Future<void> _save(MatchScore? score) async {
    final by = ref.read(appUserProvider).value?.uid;
    if (by == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(matchReportRepositoryProvider)
          .setAward(
            widget.fixture.id,
            score: score,
            reason: _reason.text,
            by: by,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppToast.error(context, appErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appUserProvider); // ready for Award it
    final f = widget.fixture;
    final home = int.tryParse(_home.text), away = int.tryParse(_away.text);
    final ready =
        home != null &&
        away != null &&
        _reason.text.trim().length >= 3 &&
        !_busy;
    Widget goals(TextEditingController c, FixtureSide side) => Expanded(
      child: TextField(
        controller: c,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(2),
        ],
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        decoration: InputDecoration(labelText: side.shortName),
        onChanged: (_) => setState(() {}),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlideUpSheetHeader(
          icon: Icons.gavel_rounded,
          title: 'Award a result',
          subtitle:
              '${f.home.name} v ${f.away.name}'
              '${_result.ending == 'noShow' ? '' : ' · on the pitch ${scoreText(_result.score)}'}',
          tone: AccentTone.gold,
        ),
        const SizedBox(height: 14),
        for (final (isHome, side) in [(true, f.home), (false, f.away)])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: _busy ? null : () => _give(home: isHome),
              child: OneLine(Text('To ${side.name}')),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            goals(_home, f.home),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text('–', style: TextStyle(fontSize: 22)),
            ),
            goals(_away, f.away),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reason,
          maxLength: 200,
          decoration: const InputDecoration(
            labelText: 'Reason (the clubs see it)',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 4),
        const Text(
          'The league table uses the awarded score. The score on the pitch '
          'stays under it.',
          style: TextStyle(fontSize: 12.5, height: 1.45),
        ),
        const SizedBox(height: 14),
        SlideUpSheetButtons(
          action: 'Award it',
          onAction: ready ? () => _save((home: home, away: away)) : null,
        ),
        if (_result.awarded != null)
          TextButton(
            onPressed: _busy ? null : () => _save(null),
            child: const Text('Remove the award'),
          ),
      ],
    );
  }
}
