import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/notification_bell.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/cup_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_calendar.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/list_dropdowns.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/match_calendar_card.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/match_card.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/domain/referee_matches.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/referee_matches_widgets.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';

/// S11e: the live lists a pull (or the laptop ↻) fetches again on the referee Matches.
final _refreshLists = <ProviderOrFamily>[
  myAppointmentsProvider,
  seasonFixturesProvider,
  seasonCupsProvider,
];

/// RD2 (3.5b): Matches, only my appointments, each with my place. A match
/// I'm taken off leaves the list (I'm told).
///
/// S11d (Isaac, 23 Dec 2026, mockup S11d): a dashboard like the team
/// Fixtures. On Coming up, my next match on the deep blue card (my place,
/// this week, done this season); two dropdowns (the list; the filter:
/// competition and my place); match cards with "You: Referee" (played
/// ones dimmed) and the main referee's name when it isn't me; 📅 in the
/// app bar shows the month with my place on each match day; 🔍 finds a
/// team or a ground.
class RefereeMatchesScreen extends ConsumerStatefulWidget {
  const RefereeMatchesScreen({
    super.key,
    this.now,
    this.list = RefereeList.coming,
  });

  /// The list it opens on.
  final RefereeList list;

  /// For tests; default: now.
  final DateTime? now;

  @override
  ConsumerState<RefereeMatchesScreen> createState() =>
      _RefereeMatchesScreenState();
}

class _RefereeMatchesScreenState extends ConsumerState<RefereeMatchesScreen> {
  // Moves matches from "coming up" to "played" and the countdown on
  late final Timer _clock;

  late RefereeList _list = widget.list;
  RefereeFilter _filter = const RefereeFilter();
  bool _calendar = false;
  bool _searching = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(RefereeMatchesScreen old) {
    super.didUpdateWidget(old);
    // The tab keeps this screen alive; a new link still decides
    if (widget.list != old.list) _list = widget.list;
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    _search = '';
    if (_searching) _calendar = false;
  });

  void _open(Appointment a) => context.open(Routes.refereeMatch(a.match.id));

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(appUserProvider).value;
    final uid = user?.uid ?? '';
    final mineAsync = ref.watch(myAppointmentsProvider);
    final fixturesAsync = ref.watch(seasonFixturesProvider);
    final error = mineAsync.error ?? fixturesAsync.error;
    final now = widget.now ?? DateTime.now();

    var found = <SearchSuggestion>[];
    final Widget content;
    if (error != null) {
      content = ErrorView(
        message: appErrorMessage(error),
        onRetry: () {
          ref.invalidate(myAppointmentsProvider);
          ref.invalidate(seasonFixturesProvider);
        },
      );
    } else if (!mineAsync.hasValue || !fixturesAsync.hasValue) {
      content = const SkeletonList(
        message: 'Finding your matches…',
        circle: false,
      );
    } else {
      final split = appointmentsOf(
        uid,
        mineAsync.requireValue,
        fixturesAsync.requireValue,
        now,
      );
      final matches = RefereeMatches(
        upcoming: split.upcoming,
        played: split.played,
      );
      final query = _searching ? _search.trim() : '';
      final shown = matches.shown(_list, _filter, query);
      if (query.isNotEmpty) {
        found = [
          for (final a in shown)
            SearchSuggestion(
              title: '${a.match.home.name} v ${a.match.away.name}',
              subtitle: [
                if (a.match.kickoffAt case final k?) formatShortDate(k),
                a.match.venue,
                'You: ${a.place.label}',
              ].join(' · '),
              leading: FixtureCrest(side: a.match.home, size: 32),
              onTap: () => _open(a),
            ),
        ];
      }
      content = matches.isEmpty
          ? const EmptyView(
              icon: Icons.sports_outlined,
              title: 'No appointments yet',
              message:
                  'When the FA appoints you to a match, it shows here and '
                  'in your bell.',
            )
          : _calendar
          ? _calendarView(matches, now)
          : _listView(matches, shown, uid, query, now);
    }

    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Matches',
        subtitle: [
          if ((user?.displayName ?? '').isNotEmpty) user!.displayName!,
          'Referee',
        ].join(' · '),
        actions: [
          IconButton(
            tooltip: _calendar ? 'List' : 'Calendar',
            onPressed: () => setState(() {
              _calendar = !_calendar;
              _searching = false;
              _search = '';
            }),
            style: _calendar
                ? IconButton.styleFrom(backgroundColor: AppColors.glassWhite)
                : null,
            icon: Icon(
              _calendar
                  ? Icons.view_agenda_rounded
                  : Icons.calendar_month_rounded,
            ),
          ),
          SearchToggleButton(open: _searching, onPressed: _toggleSearch),
          RefreshButton(lists: _refreshLists),
          const NotificationBell(),
        ],
      ),
      body: PullToRefresh(
        lists: _refreshLists,
        child: FloatingSearchLayout(
          open: _searching,
          hint: 'A team or a ground',
          onChanged: (value) => setState(() => _search = value),
          onClose: _toggleSearch,
          suggestions: found,
          noMatchHint: "None of your matches has that team or ground.",
          child: content,
        ),
      ),
    );
  }

  /// The month, my place on each of my match days (every list).
  Widget _calendarView(RefereeMatches matches, DateTime now) {
    final all = matches.shown(RefereeList.all, _filter);
    final byId = {for (final a in all) a.match.id: a};
    final fixtures = [for (final a in all) a.match];
    return ResponsiveCenter(
      maxWidth: 720,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          MatchCalendarCard(
            fixtures: fixtures,
            teamId: '',
            now: now,
            cups: {
              for (final c in ref.watch(seasonCupsProvider).value ?? const [])
                c.id: c,
            },
            startMonth: startMonth(matches.next?.match, now),
            onOpen: (f) => context.open(Routes.refereeMatch(f.id)),
            mark: (f) =>
                PlaceMark(place: byId[f.id]!.place, played: f.isPlayed(now)),
            describe: (f) =>
                '${f.home.name} v ${f.away.name}, you: '
                '${byId[f.id]!.place.label}',
            legend: const PlaceMarkLegend(),
            dayList: (day) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final f in day) _card(byId[f.id]!, '', '', now)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _listView(
    RefereeMatches matches,
    List<Appointment> shown,
    String uid,
    String query,
    DateTime now,
  ) {
    // The summary card: on Coming up, with nothing filtered or searched
    final next = _list == RefereeList.coming && !_filter.isSet && query.isEmpty
        ? matches.next
        : null;
    return ResponsiveCenter(
      maxWidth: 720,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
        children: [
          if (next != null) ...[
            RefereeNextHero(
              appointment: next,
              now: now,
              thisWeek: matches.thisWeek(now),
              done: matches.played.length,
              onTap: () => _open(next),
              onDone: () => setState(() => _list = RefereeList.played),
            ),
            const SizedBox(height: 14),
          ],
          RefereeListDropdowns(
            matches: matches,
            list: _list,
            onList: (l) => setState(() => _list = l),
            filter: _filter,
            onFilter: (f) => setState(() => _filter = f),
          ),
          const SizedBox(height: 4),
          if (query.isNotEmpty && shown.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SearchFoundLine(
                count: shown.length,
                query: query,
                one: 'match with',
                many: 'matches with',
              ),
            ),
          if (shown.isEmpty && query.isEmpty)
            ListEmptyArt(
              title: switch (_list) {
                _ when _filter.isSet => 'No matches here',
                RefereeList.coming => 'Nothing coming up',
                RefereeList.played => 'Nothing played yet',
                RefereeList.all => 'No matches here',
              },
              message: _filter.isSet
                  ? 'None of your matches fit. Choose "Any match" in the '
                        'filter.'
                  : _list == RefereeList.coming
                  ? 'Your next appointment shows here as soon as the FA '
                        'makes it.'
                  : 'Your played matches show here, newest first.',
            ),
          for (final a in shown)
            if (a != next) _card(a, uid, query, now, headed: true),
        ],
      ),
    );
  }

  /// One appointment: the match card with "You: Referee", the referee's
  /// name when it isn't me, dimmed once played.
  Widget _card(
    Appointment a,
    String uid,
    String query,
    DateTime now, {
    bool headed = false,
  }) {
    final f = a.match;
    final played = f.isPlayed(now);
    final other = otherReferee(a, uid);
    final card = Opacity(
      opacity: played ? 0.62 : 1,
      child: MatchCard(
        fixture: f,
        showOfficials: false,
        query: query,
        refereeLine: other == null ? null : RefereeLine(other),
        status: TonePill('You: ${a.place.label}', PillTone.violet),
        onTap: () => _open(a),
      ),
    );
    if (!headed) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MatchdayHeading(
          title: f.kickoffAt == null
              ? 'Date to come'
              : formatShortDate(f.kickoffAt!),
          chip: '${competitionWords(a)} · Matchday ${f.round}',
          trailing: played ? const TonePill('Played', PillTone.grey) : null,
        ),
        card,
      ],
    );
  }
}
