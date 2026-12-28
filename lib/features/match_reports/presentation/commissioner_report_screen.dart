import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_facts.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/commissioner_paper.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/commissioner_questions.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_editor.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/report_paper.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/report_steps.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/sent_steps.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// The commissioner's report (4d3, mockup 4d-commissioner-form.html, FM1
/// A): a list of nine sections. A tap opens one, "Next" goes on to the
/// following. Every answer is saved on the device at once. From 2 hours
/// before kick-off, only for the match's commissioner, and only where the
/// chairman switched it on. After the match the commissioner reads it on
/// one page, signs and sends it (4d4), like the referee's report.
///
/// On a laptop the sections stay on the left, the open one on the right.
class CommissionerReportScreen extends ConsumerStatefulWidget {
  const CommissionerReportScreen({
    super.key,
    required this.fixtureId,
    this.isFa = false,
    this.now,
  });

  final String fixtureId;

  /// An FA official who is the commissioner: back to the FA's area.
  final bool isFa;

  /// For tests.
  final DateTime? now;

  @override
  ConsumerState<CommissionerReportScreen> createState() =>
      _CommissionerReportScreenState();
}

class _CommissionerReportScreenState
    extends ConsumerState<CommissionerReportScreen> {
  static const _title = "Commissioner's report";

  /// The open section; null = the list (a phone).
  ReportSection? _section;

  /// "From the app" is open.
  bool _fromApp = false;

  /// "Read and sign" is open, and when the line was tapped; gone when they
  /// leave the page.
  bool _signing = false;
  DateTime? _signedAt;

  /// After Send: "See my report" is open.
  bool _seeing = false;

  void _sign(bool open) => setState(() {
    _signing = open;
    _signedAt = null;
  });

  void _open(ReportSection? section) => setState(() {
    _section = section;
    _fromApp = false;
  });

  String get _fallback => widget.isFa
      ? Routes.adminMatch(widget.fixtureId)
      : Routes.refereeMatch(widget.fixtureId);

  @override
  Widget build(BuildContext context) => MatchEditorGate(
    fixtureId: widget.fixtureId,
    title: _title,
    opening: "Opening the commissioner's report…",
    fallback: _fallback,
    now: widget.now ?? ref.watch(minuteProvider),
    early: CommissionerForm.opensBefore,
    isMine: (o, uid) => o.doesCommissionerJobs(uid),
    notMine: (
      'Only the commissioner',
      "The match's commissioner writes this report, or the referee when "
          'there is none.',
    ),
    builder: _asked,
  );

  /// The chairman decides where the report is asked for (4d1).
  Widget _asked(BuildContext context, Fixture f, MatchOfficials officials) {
    final settings = ref.watch(leagueSettingsProvider);
    if (!settings.hasValue && !settings.hasError) {
      return _page(
        const LoadingView(message: "Opening the commissioner's report…"),
      );
    }
    // Couldn't be read: let them write, nothing gets lost
    final asked =
        settings.value?.asksCommissionerReport(f.category, f.kickoffAt!) ??
        true;
    return asked
        ? _form(context, f, officials)
        : _page(
            const EmptyView(
              icon: Icons.assignment_outlined,
              title: 'Not asked for',
              message: "The FA doesn't ask for this report for this match.",
            ),
          );
  }

  Widget _page(Widget body) => Scaffold(
    appBar: GedfaAppBar(
      title: _title,
      leading: AppBackButton(fallback: _fallback),
    ),
    body: body,
  );

  Widget _form(BuildContext context, Fixture f, MatchOfficials officials) {
    final draft = ref.watch(commissionerDraftProvider(f.id));
    final facts =
        ref.watch(commissionerFactsProvider(f.id)) ??
        CommissionerFacts(fixture: f, officials: officials);
    final DateTime now = widget.now ?? ref.watch(minuteProvider);
    final sentRead = ref.watch(sentCommissionerReportProvider(f.id));
    final sent = sentRead.value;
    final signedHere = draft.report?.signedAt;
    // Signed: on its way, or with GEDFA. Locked.
    if (signedHere != null || (sent != null && !sent.isReturned)) {
      return _sent(f, facts, draft.report, signedHere == null ? sent : null);
    }
    // Before the match nothing can have been sent, and a draft on this
    // phone has not been: no need to wait for GEDFA then
    if (!sentRead.hasValue && draft.report == null && f.isPlayed(now)) {
      return _page(
        sentRead.hasError
            ? ErrorView(
                message: appErrorMessage(sentRead.error!),
                onRetry: () =>
                    ref.invalidate(sentCommissionerReportProvider(f.id)),
              )
            : const LoadingView(message: "Opening the commissioner's report…"),
      );
    }
    // Sent back: from what GEDFA has, until they have worked on it again
    final saved =
        sent == null ||
            (draft.report?.savedAt?.isAfter(sent.returnedAt ?? now) ?? false)
        ? draft.report
        : sent.report;
    final form = CommissionerForm(
      fixture: f,
      officials: officials,
      report: saved ?? const CommissionerReport(),
      writerUid: ref.watch(appUserProvider.select((a) => a.value?.uid)),
      refereeReport: facts.refereeReport,
    );
    if (_signing && form.isComplete && form.canSend(now)) {
      return _readAndSign(form, facts, officials.commissionerDuty!);
    }
    final wide = screenSizeOf(context) == ScreenSize.expanded;
    final onList = wide || (_section == null && !_fromApp);

    final appBar = GedfaAppBar(
      title: onList
          ? _title
          : _fromApp
          ? 'From the app'
          : _section!.title,
      subtitle: _fromApp && !onList
          ? 'Nothing to fill in here'
          : !onList
          ? 'Section ${_section!.number} of ${ReportSection.values.length}'
          : wide
          ? '${f.home.name} v ${f.away.name} · ${f.competitionLabel} · '
                'Matchday ${f.round}'
          : '${f.home.shortName} v ${f.away.shortName} · Matchday ${f.round}',
      leading: onList
          ? AppBackButton(fallback: _fallback)
          : BackButton(onPressed: () => _open(null)),
      actions: [
        if (draft.report != null && !(_fromApp && !onList))
          // A very narrow phone: only the green dot, or the title is cut off
          MediaQuery.sizeOf(context).width < 360 && !draft.saveFailed
              ? Semantics(
                  label: 'Saved',
                  child: const SavedMark(text: '', short: ''),
                )
              : SavedMark.device(
                  context,
                  failed: draft.saveFailed,
                  brief: true,
                ),
      ],
    );

    if (wide) {
      final section = _section ?? ReportSection.arrival;
      return Scaffold(
        appBar: appBar,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 340,
              child: Column(
                children: [
                  _Progress(form: form),
                  Expanded(
                    child: _list(
                      form,
                      facts,
                      now,
                      sent?.returnReason,
                      open: _fromApp ? null : section,
                    ),
                  ),
                  EditorBottomBar(child: _button(form, now)),
                ],
              ),
            ),
            VerticalDivider(
              width: 1,
              color: Theme.of(context).colorScheme.outline,
            ),
            Expanded(
              child: _scroll(
                key: ValueKey((_fromApp, section)),
                children: [
                  if (!_fromApp) ReportHeading(section.title, size: 18),
                  ..._body(form, facts, _fromApp ? null : section),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return PopScope(
      canPop: onList,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(null);
      },
      child: Scaffold(
        appBar: appBar,
        body: onList
            ? Column(
                children: [
                  _Progress(form: form),
                  Expanded(child: _list(form, facts, now, sent?.returnReason)),
                ],
              )
            : _scroll(
                key: ValueKey((_fromApp, _section)),
                children: _body(form, facts, _fromApp ? null : _section),
              ),
        bottomNavigationBar: EditorBottomBar(
          child: onList ? _button(form, now) : _next(form),
        ),
      ),
    );
  }

  Widget _scroll({required Key key, required List<Widget> children}) =>
      SingleChildScrollView(
        key: key, // each page starts at its top
        child: ResponsiveCenter(
          maxWidth: 620,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [...children, const SizedBox(height: 24)],
          ),
        ),
      );

  /// [section] null = "From the app".
  List<Widget> _body(
    CommissionerForm form,
    CommissionerFacts facts,
    ReportSection? section,
  ) => [
    if (section == null)
      FromTheApp(facts: facts, onRetry: () => _retry(form.fixture))
    else if (section == ReportSection.players)
      PlayerCheckFacts(
        facts: facts,
        onRetry: () => _retry(form.fixture),
        isFa: widget.isFa,
      )
    else
      SectionQuestions(
        form: form,
        section: section,
        ground: ref.watch(groundSaidProvider(form.fixture.id)),
        onChanged: (r) => ref
            .read(commissionerDraftProvider(form.fixture.id).notifier)
            .save(r),
      ),
  ];

  void _retry(Fixture f) {
    relistenMatch(ref, f);
    ref.invalidate(sentReportProvider(f.id));
  }

  Widget _list(
    CommissionerForm form,
    CommissionerFacts facts,
    DateTime now,
    String? sentBack, {
    ReportSection? open,
  }) => _scroll(
    key: const ValueKey('sections'),
    children: [
      if (sentBack != null) SentBackBanner(reason: sentBack),
      const SizedBox(height: 12),
      _SectionRow(
        title: 'From the app',
        line: 'Teams, kits, officials, sheets, score',
        done: true,
        open: open == null && screenSizeOf(context) == ScreenSize.expanded,
        isLast: true,
        onTap: () => setState(() => _fromApp = true),
      ),
      const SizedBox(height: 12),
      for (final s in ReportSection.values)
        _SectionRow(
          number: s.number,
          title: s.title,
          line: s == ReportSection.players ? facts.checkLine : form.line(s),
          done: s != ReportSection.notes && form.isDone(s),
          started: form.isStarted(s),
          open: s == open,
          isLast: s.next == null,
          onTap: () => _open(s),
        ),
      if (form.isComplete && !form.canSend(now))
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Text(
            'Everything is answered and saved on this device. You can send it '
            'after the match.',
            style: TextStyle(fontSize: 13, height: 1.45),
          ),
        ),
    ],
  );

  /// Under the list: to what is still missing, then to sign it.
  Widget _button(CommissionerForm form, DateTime now) => form.isComplete
      ? FilledButton(
          onPressed: form.canSend(now) ? () => _sign(true) : null,
          child: OneLine(
            Text(
              form.canSend(now) ? 'Read and sign' : 'Send it after the match',
            ),
          ),
        )
      : FilledButton(
          style: softButtonStyle(context),
          onPressed: () => _open(form.firstUnfinished),
          child: OneLine(Text('${form.totalLeft} still to answer')),
        );

  /// Under an open section: on to the next one, or back to the list.
  Widget _next(CommissionerForm form) {
    final section = _section;
    final left = section == null ? 0 : form.left(section);
    final next = left > 0 ? null : section?.next;
    return FilledButton(
      onPressed: () => _open(next),
      child: OneLine(
        Text(
          section == null
              ? 'Back'
              : left > 0
              ? 'Back, $left still to answer'
              : next == null
              ? 'Done'
              : 'Next: ${next.title}',
        ),
      ),
    );
  }

  // ---------- Signing (4d4, mockup CR2) ----------

  Widget _readAndSign(
    CommissionerForm form,
    CommissionerFacts facts,
    ({OfficialPlace place, AppointedOfficial person}) me,
  ) {
    final signedAt = _signedAt;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _sign(false);
      },
      child: ReportStepPage(
        key: const ValueKey('sign'),
        appBar: GedfaAppBar(
          title: 'Read and sign',
          subtitle: _title,
          leading: BackButton(onPressed: () => _sign(false)),
        ),
        button: FilledButton(
          onPressed: signedAt == null
              ? null
              : () => _send(form.fixture, form.whole, me.person.name, signedAt),
          child: OneLine(
            Text(
              signedAt == null ? 'Sign at the bottom first' : 'Send to GEDFA',
            ),
          ),
        ),
        children: [
          CommissionerPaper(
            form: form,
            facts: facts,
            name: me.person.name,
            role: me.place.label.toLowerCase(),
            signedAt: signedAt,
            onSign: () =>
                setState(() => _signedAt = widget.now ?? DateTime.now()),
          ),
          const SigningNote(more: ' Only the FA can read it.'),
        ],
      ),
    );
  }

  Future<void> _send(
    Fixture f,
    CommissionerReport report,
    String name,
    DateTime signedAt,
  ) async {
    await ref
        .read(commissionerDraftProvider(f.id).notifier)
        .save(report.signed(signedAt, name));
    if (!mounted) return;
    _open(null);
    _sign(false);
    await ref.read(commissionerSenderProvider(f.id).notifier).send();
  }

  Widget _sent(
    Fixture f,
    CommissionerFacts facts,
    CommissionerReport? draft,
    SentCommissionerReport? sent,
  ) {
    // Listening sends it (again), and clears the draft when GEDFA has it
    final refused = ref.watch(commissionerSenderProvider(f.id));
    final sender = ref.read(commissionerSenderProvider(f.id).notifier);
    final signedAt = sent?.signedAt ?? draft!.signedAt!;
    final word = refused
        ? 'Not sent'
        : sent == null
        ? 'Waiting'
        : sent.isRead
        ? 'Read'
        : 'Sent';
    void see(bool open) => setState(() => _seeing = open);
    return PopScope(
      canPop: !_seeing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) see(false);
      },
      child: ReportStepPage(
        key: ValueKey(('sent', _seeing)),
        appBar: GedfaAppBar(
          title: _title,
          subtitle:
              '${f.home.shortName} v ${f.away.shortName} · Matchday ${f.round}',
          leading: _seeing
              ? BackButton(onPressed: () => see(false))
              : AppBackButton(fallback: _fallback),
          actions: [
            // No room beside the title on a very narrow phone; the page
            // says it in big letters
            if (MediaQuery.sizeOf(context).width >= 360)
              SavedMark(text: word, short: word, bad: refused),
          ],
        ),
        button: refused
            ? Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: sender.unlock,
                      child: const OneLine(Text('Open it')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: sender.send,
                      child: const OneLine(Text('Try again')),
                    ),
                  ),
                ],
              )
            : FilledButton(
                style: softButtonStyle(context),
                onPressed: () => see(!_seeing),
                child: OneLine(Text(_seeing ? 'Back' : 'See my report')),
              ),
        children: [
          if (_seeing)
            CommissionerPaper(
              form: CommissionerForm.signed(f, sent?.report ?? draft!),
              facts: facts,
              name: sent?.writerName ?? draft?.signedBy ?? '',
              role:
                  (sent?.place ??
                          facts.officials?.commissionerDuty?.place ??
                          OfficialPlace.commissioner)
                      .label
                      .toLowerCase(),
              signedAt: signedAt,
            )
          else
            CommissionerSentSteps(
              signedAt: signedAt,
              dueAt: _dueAt(f, facts),
              sent: sent,
              refused: refused,
            ),
        ],
      ),
    );
  }
}

/// 24 hours after the final whistle, as for the referee's report.
DateTime _dueAt(Fixture f, CommissionerFacts facts) => SentReport.dueAt(
  f,
  finalWhistle: facts.refereeReport?.end.times[ReportTime.finalWhistle],
);

/// "3 of 8 sections done · Due Sun 20 Dec, 4:56 pm", and a green line.
class _Progress extends StatelessWidget {
  const _Progress({required this.form});

  final CommissionerForm form;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final done = form.sectionsDone, all = ReportSection.counted.length;
    final due = SentReport.dueAt(
      form.fixture,
      finalWhistle: form.refereeReport?.end.times[ReportTime.finalWhistle],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: ResponsiveCenter(
        maxWidth: 620,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Side by side, or under each other on a narrow phone
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(
                    '$done of $all sections done',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Due ${formatShortDate(due)}, ${formatTime(due)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TweenAnimationBuilder<double>(
                tween: Tween(end: done / all),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 350),
                builder: (_, value, _) => ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: value,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(9),
                    color: dark ? AppColors.darkGreen : AppColors.greenInk,
                    backgroundColor: scheme.outline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({
    required this.title,
    required this.line,
    required this.onTap,
    this.number,
    this.done = false,
    this.started = false,
    this.open = false,
    this.isLast = false,
  });

  final int? number;
  final String title;
  final String line;
  final bool done;
  final bool started;

  /// Laptop: shown on the right.
  final bool open;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final edge = BorderSide(color: scheme.outline);
    final pill = dark ? AppColors.darkNavPill : AppColors.navPill;
    final (back, ink) = done
        ? (AccentTone.green.background(dark), AccentTone.green.foreground(dark))
        : started
        ? (AccentTone.gold.background(dark), AccentTone.gold.foreground(dark))
        : (pill, scheme.primary);
    return Material(
      color: open ? pill : scheme.surface,
      shape: Border(top: edge, bottom: isLast ? edge : BorderSide.none),
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: back, shape: BoxShape.circle),
                child: done
                    ? Icon(Icons.check_rounded, size: 18, color: ink)
                    : Text(
                        '$number',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      line,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
