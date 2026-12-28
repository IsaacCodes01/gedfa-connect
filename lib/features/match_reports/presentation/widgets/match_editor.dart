import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_sheets.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/match_timeline.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/player_grid.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/locked_views.dart';

/// Everything before the page itself, for the report (4a1) and the live
/// log (4a2): the match and its officials opened, the right person, and
/// kick-off passed. Then [builder] draws the page.
class MatchEditorGate extends ConsumerWidget {
  const MatchEditorGate({
    super.key,
    required this.fixtureId,
    required this.title,
    required this.opening,
    required this.fallback,
    required this.now,
    required this.isMine,
    required this.notMine,
    required this.builder,
    this.early = Duration.zero,
  });

  final String fixtureId;
  final String title;

  /// It opens this long before kick-off (the commissioner's report).
  final Duration early;

  /// "Opening the match report…"
  final String opening;
  final String fallback;
  final DateTime now;
  final bool Function(MatchOfficials officials, String uid) isMine;

  /// Title and message for anyone else.
  final (String, String) notMine;
  final Widget Function(BuildContext, Fixture, MatchOfficials) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixture = ref.watch(fixtureProvider(fixtureId));
    final officials = ref.watch(matchOfficialsProvider(fixtureId));
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));

    Widget page(Widget body) => Scaffold(
      appBar: GedfaAppBar(
        title: title,
        leading: AppBackButton(fallback: fallback),
      ),
      body: body,
    );

    if (fixture.hasError || officials.hasError) {
      return page(
        ErrorView(
          message: appErrorMessage(fixture.error ?? officials.error!),
          onRetry: () => ref
            ..invalidate(fixtureProvider(fixtureId))
            ..invalidate(matchOfficialsProvider(fixtureId)),
        ),
      );
    }
    if (!fixture.hasValue || !officials.hasValue) {
      return page(LoadingView(message: opening));
    }
    final f = fixture.value;
    if (f == null) {
      return page(
        const EmptyView(
          icon: Icons.event_busy_outlined,
          title: 'Match not found',
          message: 'It may have been removed.',
        ),
      );
    }
    final o = officials.value;
    if (uid == null || o == null || !isMine(o, uid)) {
      return page(
        EmptyView(
          icon: Icons.lock_outline_rounded,
          title: notMine.$1,
          message: notMine.$2,
        ),
      );
    }
    if (!canWriteReport(f, now.add(early))) {
      final opens = f.kickoffAt?.subtract(early);
      return page(
        EmptyView(
          icon: Icons.schedule_rounded,
          title: f.isScheduled ? 'Not yet' : 'Match not played',
          message: f.isScheduled && opens != null
              ? 'It opens '
                    '${early == Duration.zero ? 'at' : '${early.inHours} hours before'}'
                    ' kick-off, ${formatShortDate(opens)} at '
                    '${formatTime(opens)}.'
              : 'This match was postponed or cancelled.',
        ),
      );
    }
    return builder(context, f, o);
  }
}

/// Both teams' names: from the sheets, or the copy kept on the device
/// ([kept]) when there is no signal.
({Map<String, ReportSquad> squads, bool loading, bool unread}) watchSquads(
  WidgetRef ref,
  Fixture f,
  Map<String, ReportSquad> kept,
) {
  final sheets = {
    for (final id in [f.home.id, f.away.id])
      id: ref.watch(teamSheetProvider((f.id, id))),
  };
  final squads = {
    for (final MapEntry(key: id, value: sheet) in sheets.entries)
      id: switch (sheet.value) {
        final s? when s.playerCount > 0 => ReportSquad.fromSheet(s),
        _ => kept[id] ?? const ReportSquad(),
      },
  };
  bool lacking(String id) => squads[id]!.isEmpty;
  return (
    squads: squads,
    loading: sheets.entries.any(
      (s) => lacking(s.key) && s.value.isLoading && !s.value.hasError,
    ),
    unread: sheets.entries.any((s) => lacking(s.key) && s.value.hasError),
  );
}

/// The match under one's thumb (mockup 4a, option A): the scoreboard, the
/// timeline, and Goal / Card / Sub. It asks the questions; what is done
/// with an answer is up to the page (the report saves on the device, the
/// live log also sends it). On a laptop the two teams stand beside the
/// timeline.
class MatchEditor extends ConsumerStatefulWidget {
  const MatchEditor({
    super.key,
    required this.appBar,
    required this.match,
    required this.board,
    required this.periods,
    required this.button,
    required this.onPut,
    required this.onRemove,
    required this.onAddedTime,
    this.sheetsUnread = false,
    this.top = const [],
    this.bottom,
    this.closing,
    this.beside = false,
  });

  /// Null when it stands beside another page ([beside]).
  final PreferredSizeWidget? appBar;

  /// Half of a laptop's width (4d5): drawn as on a phone.
  final bool beside;
  final ReportContext match;
  final Widget board;

  /// How many halves are over.
  final int periods;

  /// The big button at the bottom.
  final Widget button;

  /// Adds the event, or corrects the one with its ID. Gives the ID it was
  /// saved under.
  final int Function(MatchEvent) onPut;
  final ValueChanged<MatchEvent> onRemove;
  final void Function(int period, int minutes) onAddedTime;
  final bool sheetsUnread;

  /// Above the timeline: "Filled from the live log…", "New from…".
  final List<Widget> top;

  /// Under the timeline: a small way to something rare.
  final Widget? bottom;

  /// The timeline's last line when the match didn't finish.
  final String? closing;

  @override
  ConsumerState<MatchEditor> createState() => _MatchEditorState();
}

class _MatchEditorState extends ConsumerState<MatchEditor> {
  /// The event just added slides into the timeline.
  int? _newId;

  /// Laptop: the team shown on the right.
  String? _teamId;

  void _put(MatchEvent e) {
    final id = widget.onPut(e);
    setState(() => _newId = id);
  }

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final f = match.fixture;
    final timeline = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...widget.top,
        if (widget.sheetsUnread)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LoadProblemLine(
              title: "The team sheets didn't open",
              onRetry: () => relistenMatch(ref, f),
            ),
          ),
        MatchTimeline(
          report: match.report,
          clock: match.clock,
          kickoff: 'Kick-off ${formatTime(f.kickoffAt!)}',
          periods: widget.periods,
          subsBase: match.subsBase,
          newId: _newId,
          onEvent: (e) => _openEvent(match, e),
          onAddedTime: (p) => _addedTime(match, p),
          closing: widget.closing,
        ),
        ?widget.bottom,
      ],
    );

    if (!widget.beside && screenSizeOf(context) == ScreenSize.expanded) {
      return Scaffold(appBar: widget.appBar, body: _wide(match, timeline));
    }
    return Scaffold(
      appBar: widget.appBar,
      body: Column(
        children: [
          widget.board,
          Expanded(
            child: SingleChildScrollView(
              child: ResponsiveCenter(maxWidth: 620, child: timeline),
            ),
          ),
        ],
      ),
      bottomNavigationBar: EditorBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (final (type, glyph, label) in const [
                  (MatchEventType.goal, MatchGlyph.goal, 'Goal'),
                  (MatchEventType.card, MatchGlyph.yellow, 'Card'),
                  (MatchEventType.sub, MatchGlyph.sub, 'Sub'),
                ])
                  Expanded(
                    child: _AddButton(
                      glyph: glyph,
                      label: label,
                      onTap: () => _add(match, type),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            widget.button,
          ],
        ),
      ),
    );
  }

  Widget _wide(ReportContext match, Widget timeline) {
    final f = match.fixture;
    final team = _teamId ?? f.home.id;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            children: [
              widget.board,
              Expanded(
                child: SingleChildScrollView(
                  child: ResponsiveCenter(maxWidth: 620, child: timeline),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 400,
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              children: [
                TeamSwitch(
                  fixture: f,
                  teamId: team,
                  onChanged: (id) => setState(() => _teamId = id),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: PlayerGrid(
                      fixture: f,
                      report: match.report,
                      teamId: team,
                      showOfficials: true,
                      onPick: (id) => _addFor(match, team, id),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: widget.button,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------- Asking ----------

  Future<void> _add(
    ReportContext match,
    MatchEventType type, {
    String? teamId,
    String? personId,
    CardColour card = CardColour.yellow,
  }) async {
    final e = await showAddEventSheet(
      context,
      match,
      type: type,
      teamId: teamId,
      personId: personId,
      card: card,
    );
    if (e != null && mounted) {
      _put(e);
    }
  }

  Future<void> _addFor(ReportContext match, String team, String person) async {
    final what = await showWhatHappenedSheet(
      context,
      match,
      teamId: team,
      personId: person,
    );
    if (what == null || !mounted) return;
    await _add(match, what.$1, teamId: team, personId: person, card: what.$2);
  }

  Future<void> _openEvent(ReportContext match, MatchEvent e) async {
    // A card with no reason: straight to what is missing
    final choice = match.report.needsReason(e)
        ? EventChoice.correct
        : await showEventSheet(context, match, e);
    if (choice == null || !mounted) return;
    switch (choice) {
      case EventChoice.remove:
        widget.onRemove(e);
      case EventChoice.correct:
        final changed = await showCorrectEventSheet(context, match, e);
        if (changed != null && mounted) {
          _put(changed);
        }
      case EventChoice.assist:
        final id = await showAssistSheet(context, match, e);
        if (id != null && mounted) {
          _put(e.withAssist(id.isEmpty ? null : id));
        }
    }
  }

  Future<void> _addedTime(ReportContext match, int period) async {
    final minutes = await showAddedTimeSheet(
      context,
      half: match.clock.periodName(period),
      value: match.report.addedTime[period],
    );
    if (minutes != null && mounted) widget.onAddedTime(period, minutes);
  }
}

/// "● Saved on this phone" in the app bar: [text] is shorter on a narrow
/// phone ([short]); red when something is wrong ([bad]).
class SavedMark extends StatelessWidget {
  const SavedMark({
    super.key,
    required this.text,
    required this.short,
    this.bad = false,
  });

  /// On this device, not (yet) with GEDFA.
  /// [brief]: just "Saved", where the page's title needs the room.
  factory SavedMark.device(
    BuildContext context, {
    required bool failed,
    bool brief = false,
  }) => SavedMark(
    text: failed
        ? 'Not saved'
        : brief && MediaQuery.sizeOf(context).width < 600
        ? 'Saved'
        : MediaQuery.sizeOf(context).width < 600
        ? 'Saved on this phone'
        : 'Saved on this device',
    short: failed ? 'Not saved' : 'Saved',
    bad: failed,
  );

  final String text;
  final String short;
  final bool bad;

  @override
  Widget build(BuildContext context) => Center(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.circle,
          size: 8,
          color: bad ? AppColors.redGlow : AppColors.darkGreen,
        ),
        const SizedBox(width: 6),
        Text(
          MediaQuery.sizeOf(context).width < 360 ? short : text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: bad ? AppColors.redGlow : AppColors.navPill,
          ),
        ),
        const SizedBox(width: 4),
      ],
    ),
  );
}

class EditorBottomBar extends StatelessWidget {
  const EditorBottomBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  final MatchGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      minimumSize: const Size(0, 52),
      foregroundColor: Theme.of(context).colorScheme.onSurface,
    ),
    child: OneLine(
      Row(
        children: [
          MatchIcon(glyph, size: 24),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}
