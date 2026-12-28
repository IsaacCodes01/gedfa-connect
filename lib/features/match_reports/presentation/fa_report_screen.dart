import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_sheets.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/fa_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/flip_score_board.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/report_paper.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sheet_photo_step.dart';

/// The FA checks the referee's report (4c): the same timeline the referee
/// wrote. A tap corrects a detail; Approve opens it to the two clubs; or it
/// goes back to the referee with a reason. The score itself isn't
/// approved: everyone saw it. A correction that changes it warns first.
///
/// A match with a commissioner's report has two tabs, Referee and
/// Commissioner (4d5, mockup CR5 A); on a laptop both side by side (CR7).
class FaReportScreen extends ConsumerStatefulWidget {
  const FaReportScreen({
    super.key,
    required this.fixtureId,
    this.commissioner = false,
  });

  final String fixtureId;

  /// Opens on the commissioner's report (4d5).
  final bool commissioner;

  @override
  ConsumerState<FaReportScreen> createState() => _FaReportScreenState();
}

class _FaReportScreenState extends ConsumerState<FaReportScreen> {
  bool _busy = false;
  late bool _onCommissioner = widget.commissioner;

  String get _fallback => Routes.adminMatch(widget.fixtureId);

  Future<bool> _run(Future<void> Function(String uid) task) async {
    final uid = ref.read(appUserProvider).value?.uid;
    if (uid == null || _busy) return false;
    setState(() => _busy = true);
    try {
      await task(uid);
      return true;
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _correct(
    Fixture f,
    MatchReport before,
    MatchReport after,
  ) async {
    final was = playedScore(before), now = playedScore(after);
    if (was != now) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.goldDark,
            size: 36,
          ),
          title: const Text('This changes the score'),
          content: Text(
            '${f.home.shortName} ${scoreText(was)} ${f.away.shortName} becomes '
            '${f.home.shortName} ${scoreText(now)} ${f.away.shortName}. The '
            'league table counts the new score, and the clubs see "Score '
            'corrected by the FA".',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep it'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Change the score'),
            ),
          ],
        ),
      );
      if (sure != true) return;
    }
    await _run(
      (uid) =>
          ref.read(matchReportRepositoryProvider).correct(f, after, by: uid),
    );
  }

  Future<void> _approve(Fixture f) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve the report?'),
        content: Text(
          '${f.home.name} and ${f.away.name} then see the scorers, cards and '
          "substitutions. After that the details can't be corrected.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not yet'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final name = ref.read(currentUserProvider).value?.displayName?.trim() ?? '';
    final done = await _run(
      (uid) => ref
          .read(matchReportRepositoryProvider)
          .approve(f.id, by: uid, byName: name.isEmpty ? 'FA' : name),
    );
    if (done && mounted) {
      AppToast.success(context, 'Approved. The clubs can see the details.');
      // The commissioner's still waits: on to that one
      final other = ref.read(sentCommissionerReportProvider(f.id)).value;
      if (other != null &&
          other.isWaiting &&
          other.writerId != ref.read(appUserProvider).value?.uid) {
        setState(() => _onCommissioner = true);
      } else {
        context.goBack(_fallback);
      }
    }
  }

  Future<void> _sendBack(Fixture f, SentReport sent) async {
    final reason = await showTextSheet(
      context,
      icon: Icons.reply_rounded,
      title: 'Send it back',
      subtitle: 'To ${sent.refereeName}, referee',
      tone: AccentTone.gold,
      label: 'What should be corrected?',
      minLength: 3,
      maxLength: 300,
      action: 'Send back',
    );
    if (reason == null || !mounted) return;
    final done = await _run(
      (uid) => ref
          .read(matchReportRepositoryProvider)
          .sendBack(f.id, reason: reason, by: uid),
    );
    if (done && mounted) context.goBack(_fallback);
  }

  @override
  Widget build(BuildContext context) {
    // Kept ready for the save buttons
    ref
      ..watch(appUserProvider)
      ..watch(currentUserProvider);
    final fixture = ref.watch(fixtureProvider(widget.fixtureId));
    final f = fixture.value;
    final both = f == null
        ? false
        : ref.watch(hasCommissionerReportProvider(f));
    final wide = screenSizeOf(context) == ScreenSize.expanded;
    final bar = GedfaAppBar(
      title: both ?? false ? 'Review the reports' : 'Review the report',
      subtitle: f == null
          ? null
          : wide
          ? '${f.home.name} v ${f.away.name} · ${f.competitionLabel} · '
                'Matchday ${f.round}'
          : '${f.home.shortName} v ${f.away.shortName} · Matchday ${f.round}',
      leading: AppBackButton(fallback: _fallback),
    );
    if (f != null && both == null) {
      return Scaffold(
        appBar: bar,
        body: const LoadingView(message: 'Opening the report…'),
      );
    }
    if (f == null || !both!) return _referee(bar);

    if (wide) {
      return Scaffold(
        appBar: bar,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _referee(null)),
            VerticalDivider(
              width: 1,
              color: Theme.of(context).colorScheme.outline,
            ),
            SizedBox(
              width: 440,
              child: CommissionerReading(fixture: f, heading: true),
            ),
          ],
        ),
      );
    }
    final refs = ref.watch(sentReportProvider(f.id)).value;
    final commRead = ref.watch(sentCommissionerReportProvider(f.id));
    final comm = commRead.value;
    final isLate = !ref.watch(minuteProvider).isBefore(SentReport.dueAt(f));
    final tabs = _TwoTabs(
      bar: bar,
      onSecond: _onCommissioner,
      onChanged: (second) => setState(() => _onCommissioner = second),
      first: (
        'Referee',
        waiting: refs?.status == ReportStatus.submitted,
        done: refs?.isApproved ?? false,
        late: f.result == null && isLate,
      ),
      second: (
        'Commissioner',
        waiting: comm?.isWaiting ?? false,
        done: comm?.isRead ?? false,
        late: commRead.hasValue && comm == null && isLate,
      ),
    );
    return _onCommissioner
        ? CommissionerReading(fixture: f, appBar: tabs)
        : _referee(tabs);
  }

  /// The referee's report. [appBar] null = beside the commissioner's.
  Widget _referee(PreferredSizeWidget? appBar) {
    final fixture = ref.watch(fixtureProvider(widget.fixtureId));
    final read = ref.watch(sentReportProvider(widget.fixtureId));
    final notes = ref.watch(reportNotesProvider(widget.fixtureId));
    final f = fixture.value;
    final sent = read.value;
    if (fixture.hasError || read.hasError || notes.hasError) {
      return Scaffold(
        appBar: appBar,
        body: ErrorView(
          message: appErrorMessage(fixture.error ?? read.error ?? notes.error!),
          onRetry: () => ref
            ..invalidate(fixtureProvider(widget.fixtureId))
            ..invalidate(sentReportProvider(widget.fixtureId))
            ..invalidate(reportNotesProvider(widget.fixtureId)),
        ),
      );
    }
    if (!fixture.hasValue || !read.hasValue || !notes.hasValue) {
      return Scaffold(
        appBar: appBar,
        body: const LoadingView(message: 'Opening the report…'),
      );
    }
    if (f == null ||
        f.result == null ||
        sent == null ||
        sent.status != ReportStatus.submitted) {
      return Scaffold(
        appBar: appBar,
        body: EmptyView(
          icon: Icons.fact_check_outlined,
          title: 'Nothing to review',
          message: switch (sent?.status) {
            ReportStatus.approved => 'This report is approved.',
            ReportStatus.returned => 'It is with the referee, to correct.',
            _ => "The referee hasn't sent it yet.",
          },
        ),
      );
    }

    final report = withNotes(sent.report, notes.value);
    final clock = MatchClock.of(f, extraTime: report.playedExtraTime);
    final settings =
        ref.watch(leagueSettingsProvider).value ?? const LeagueSettings();
    final (home, away) = report.score(upTo: clock.half);
    void save(MatchReport after) => _correct(f, report, after);

    return MatchEditor(
      appBar: appBar,
      beside: appBar == null,
      match: ReportContext(
        fixture: f,
        report: report,
        clock: clock,
        subsBase: settings.matchdaySubs,
      ),
      board: FlipScoreBoard(
        fixture: f,
        score: report.score(),
        line:
            'Half-time $home–$away · ${formatShortDate(f.kickoffAt!)} · '
            '${f.venue}',
      ),
      periods: report.halvesBeforeStop(clock) ?? clock.edges.length,
      closing: report.end.finished
          ? null
          : '${report.end.ending.label}'
                "${report.end.minute == null ? '' : " at ${report.end.minute}'"}",
      top: [
        if (appBar == null)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              "The referee's report",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        _FromReferee(fixture: f, sent: sent, report: report),
      ],
      bottom: TextButton(
        onPressed: _busy ? null : () => _sendBack(f, sent),
        child: const Text('Send it back to the referee'),
      ),
      button: BusyButton(
        label: 'Approve the report',
        busyLabel: 'Saving…',
        busy: _busy,
        onPressed: () => _approve(f),
      ),
      onPut: (e) {
        save(report.withEvent(e));
        return e.id;
      },
      onRemove: (e) => save(report.withoutEvent(e.id)),
      onAddedTime: (period, minutes) => save(
        report.copyWith(addedTime: {...report.addedTime, period: minutes}),
      ),
    );
  }
}

typedef _Tab = (String label, {bool waiting, bool done, bool late});

/// The app bar with the two tabs under it: a gold dot on a report that
/// waits, a red one when it is late, a green tick on one that is done.
class _TwoTabs extends StatelessWidget implements PreferredSizeWidget {
  const _TwoTabs({
    required this.bar,
    required this.first,
    required this.second,
    required this.onSecond,
    required this.onChanged,
  });

  final GedfaAppBar bar;
  final _Tab first;
  final _Tab second;
  final bool onSecond;
  final ValueChanged<bool> onChanged;

  static const _height = 48.0;

  @override
  Size get preferredSize => Size.fromHeight(bar.preferredSize.height + _height);

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: Column(
      children: [
        Expanded(child: bar),
        SizedBox(
          height: _height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _tab(context, first, !onSecond, false)),
              Expanded(child: _tab(context, second, onSecond, true)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tab(BuildContext context, _Tab tab, bool selected, bool isSecond) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${tab.$1}${tab.late
              ? ', late'
              : tab.waiting
              ? ', waiting'
              : tab.done
              ? ', done'
              : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onChanged(isSecond),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 3,
                color: selected ? AppColors.ghanaGold : scheme.outline,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  tab.$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? null : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (tab.waiting || tab.late)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(left: 8),
                  decoration: BoxDecoration(
                    color: tab.late
                        ? AccentTone.red.foreground(dark)
                        : AppColors.ghanaGold,
                    shape: BoxShape.circle,
                  ),
                )
              else if (tab.done)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AccentTone.green.foreground(dark),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who signed and when, how it ended, and what only the FA sees.
class _FromReferee extends StatelessWidget {
  const _FromReferee({
    required this.fixture,
    required this.sent,
    required this.report,
  });

  final Fixture fixture;
  final SentReport sent;
  final MatchReport report;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final end = report.end;
    final late_ = sent.isLate(fixture);
    final incidents = [
      ...end.incidents,
      if ((end.ownIncident ?? '').isNotEmpty) end.ownIncident!,
      for (final e in report.events)
        if (e.serious)
          'Serious injury: ${report.personText(e.teamId, e.playerId)}',
    ];
    final corrected = fixture.result!.isScoreCorrected;
    Widget line(String head, String text, {bool warn = false}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$head ',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: warn ? scheme.error : scheme.onSurface,
              ),
            ),
            TextSpan(text: text),
          ],
        ),
        style: TextStyle(
          fontSize: 12.5,
          height: 1.45,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
    String when(DateTime d) => '${formatShortDate(d)}, ${formatTime(d)}';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            line(
              late_ ? 'Sent late.' : 'Signed',
              '${late_ ? 'Signed ' : ''}${when(sent.signedAt)} by '
              '${sent.refereeName}.'
              '${sent.sentAt == null ? '' : ' Arrived ${when(sent.sentAt!)}.'}',
              warn: late_,
            ),
            if (!end.finished)
              line('${end.ending.label}:', end.reason ?? '', warn: true),
            if (corrected)
              line(
                'Score corrected.',
                "The referee's was ${scoreText(fixture.result!.sent!)}.",
              ),
            if (incidents.isNotEmpty)
              line('Incidents, for the FA only:', '${incidents.join('. ')}.'),
            if (end.notes.isNotEmpty) line('Notes:', end.notes),
            if (end.sheetPhotoUrl case final url?)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => openSheetPhoto(context, url),
                  icon: const Icon(Icons.photo_outlined, size: 20),
                  label: const Text('See the signed sheet photo'),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: const GedfaAppBar(
                        title: 'The signed report',
                        leading: BackButton(),
                      ),
                      body: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: ResponsiveCenter(
                          maxWidth: 620,
                          child: ReportPaper(
                            fixture: fixture,
                            report: report,
                            name: sent.refereeName,
                            signedAt: sent.signedAt,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                icon: const Icon(Icons.description_outlined, size: 20),
                label: const Text('See the signed report'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
