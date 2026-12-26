import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/utils/open_link.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/navy_card.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/domain/referee_home.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/cant_make_it.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/referee_kits.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';

// HT2 (mockup ht-home-screens.html, Referee): the cards of the referee's
// Home.

/// How wide the big kits are.
const bigKitWidth = 42.0;

/// "2–1", or a dash while nobody knows the score.
String _score(LiveLog? log, Fixture f) {
  if (log == null || log.isEmpty) return '–';
  final (home, away) = log.toReport(f, const {}).score();
  return scoreText((home: home, away: away));
}

// ---------- Small pieces ----------

/// Two buttons side by side, or one.
class _Buttons extends StatelessWidget {
  const _Buttons(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: child),
        ],
      ],
    ),
  );
}

ButtonStyle _smallButton(BuildContext context) => FilledButton.styleFrom(
  minimumSize: const Size(0, 36),
  padding: const EdgeInsets.symmetric(horizontal: 12),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
);

class DirectionsButton extends StatelessWidget {
  const DirectionsButton({super.key, required this.venue});

  final String venue;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    style: _smallButton(context),
    onPressed: () => openLink(directionsLink(venue)),
    icon: const Icon(Icons.directions_rounded, size: 18),
    label: const Text(
      'Directions',
      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
    ),
  );
}

/// Both crests with something between them: the kick-off, or the score.
class _Versus extends StatelessWidget {
  const _Versus({
    required this.fixture,
    required this.big,
    required this.small,
    this.mini = false,
  });

  final Fixture fixture;
  final String big;
  final String small;

  /// Smaller crests with the short names (the cards of match day).
  final bool mini;

  @override
  Widget build(BuildContext context) {
    Widget side(FixtureSide s) => Expanded(
      child: Column(
        children: [
          FixtureCrest(side: s, size: mini ? 40 : 50),
          const SizedBox(height: 5),
          Text(
            mini ? s.shortName : s.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(0, mini ? 4 : 12, 0, mini ? 0 : 10),
      child: Row(
        children: [
          side(fixture.home),
          const SizedBox(width: 6),
          Column(
            children: [
              Text(
                big,
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                small,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
          side(fixture.away),
        ],
      ),
    );
  }
}

/// The three kits, the referee's own between the two teams'.
class BigKits extends StatelessWidget {
  const BigKits({super.key, required this.appointment, this.lines = true});

  final Appointment appointment;

  /// A line above and under (off when it has a card of its own).
  final bool lines;

  @override
  Widget build(BuildContext context) {
    final f = appointment.match;
    final scheme = Theme.of(context).colorScheme;
    final colours = refereeColoursFor(f).take(2).toList();
    // The commissioner wears no referee kit
    final who = appointment.place == OfficialPlace.commissioner
        ? 'Referee'
        : 'You';
    final line = BorderSide(color: dashboardBorder(context));

    Widget place(List<Widget> kits, String text, {bool mine = false}) => Column(
      children: [
        SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, kit) in kits.indexed) ...[
                if (i > 0) const SizedBox(width: 7),
                kit,
              ],
            ],
          ),
        ),
        const SizedBox(height: 5),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: mine ? 12 : 11.5,
              height: 1.3,
              fontWeight: mine ? FontWeight.w600 : FontWeight.w400,
              color: mine ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.only(top: 11, bottom: 9),
      decoration: BoxDecoration(
        border: lines ? Border(top: line, bottom: line) : null,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 4,
              child: place([
                SmallTeamKit(kit: f.kits.home.kit, width: bigKitWidth),
              ], f.home.name),
            ),
            VerticalDivider(width: 1, color: line.color),
            Expanded(
              flex: 5,
              child: place(
                [
                  for (final (name, colour) in colours)
                    RefereeKit(name: name, colour: colour, width: bigKitWidth),
                ],
                colours.isEmpty
                    ? 'Every referee colour clashes: ask the FA'
                    : '$who: ${[for (final c in colours) c.$1].join(' or ')}',
                mine: true,
              ),
            ),
            VerticalDivider(width: 1, color: line.color),
            Expanded(
              flex: 4,
              child: place([
                SmallTeamKit(kit: f.kits.away.kit, width: bigKitWidth),
              ], f.away.name),
            ),
          ],
        ),
      ),
    );
  }
}

/// The other officials of the match: initials, name and place.
class CrewRow extends StatelessWidget {
  const CrewRow({super.key, required this.officials, required this.uid});

  final MatchOfficials officials;
  final String uid;

  static bool hasOthers(MatchOfficials o, String uid) =>
      o.places.values.any((p) => p.uid != uid);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final place in OfficialPlace.values)
          if (officials[place] case final who? when who.uid != uid)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AccentTone.grey.background(dark),
                      child: Text(
                        initialsFor(who.name),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      shortName(who.name),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    // "Commissioner" stays whole on a narrow phone
                    OneLine(
                      Text(
                        place.label,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

// ---------- Another day ----------

/// The next appointment: my place, the day, the big kits, the ground, the
/// other officials, and the two buttons.
class NextAppointmentCard extends ConsumerWidget {
  const NextAppointmentCard({
    super.key,
    required this.appointment,
    required this.uid,
    required this.now,
  });

  final Appointment appointment;
  final String uid;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = appointment;
    final f = a.match;
    final scheme = Theme.of(context).colorScheme;
    final kickoff = f.kickoffAt;
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The pills go under the words on a very narrow phone
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                '${f.competitionLabel} · Matchday ${f.round}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  FixtureTag('You: ${a.place.label}', tone: AccentTone.violet),
                  if (kickoff != null) FixtureTag(countdownLabel(kickoff, now)),
                ],
              ),
            ],
          ),
          _Versus(
            fixture: f,
            big: kickoff == null ? 'TBC' : formatTime(kickoff),
            small: kickoff == null ? 'Postponed' : formatShortDate(kickoff),
          ),
          BigKits(appointment: a),
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(f.venue, style: const TextStyle(fontSize: 12.5)),
              ),
              const SizedBox(width: 8),
              DirectionsButton(venue: f.venue),
            ],
          ),
          if (CrewRow.hasOthers(a.officials, uid)) ...[
            const SizedBox(height: 12),
            CrewRow(officials: a.officials, uid: uid),
          ],
          _Buttons([
            FilledButton(
              onPressed: () => context.open(Routes.refereeMatch(f.id)),
              child: const OneLine(Text('Match details')),
            ),
            if (maySayCantMakeIt(f, now))
              FilledButton.tonal(
                onPressed: () => askCantMakeIt(context, ref, a),
                child: const OneLine(Text("Can't make it")),
              ),
          ]),
        ],
      ),
    );
  }
}

/// Coming up: one row for each match, the soonest first.
class RefereeComingUpCard extends StatelessWidget {
  const RefereeComingUpCard({super.key, required this.appointments});

  final List<Appointment> appointments;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    // On a very narrow phone my place goes under the match
    final narrow = MediaQuery.sizeOf(context).width < 350;
    return DashboardCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Column(
        children: [
          for (final (i, a) in appointments.indexed) ...[
            if (i > 0) Divider(height: 1, color: dashboardBorder(context)),
            InkWell(
              onTap: () => context.open(Routes.refereeMatch(a.match.id)),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 46,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          OneLine(
                            Text(
                              a.match.kickoffAt == null
                                  ? 'TBC'
                                  : formatDayMonth(a.match.kickoffAt!),
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (a.match.kickoffAt case final k?)
                            Text(
                              formatShortDate(k).substring(0, 3),
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.25,
                                fontWeight: FontWeight.w500,
                                color: muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    FixtureCrest(side: a.match.home, size: 34),
                    const SizedBox(width: 2),
                    FixtureCrest(side: a.match.away, size: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${a.match.home.shortName} v '
                            '${a.match.away.shortName}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            [
                              a.match.competitionLabel,
                              [
                                if (a.match.kickoffAt case final k?)
                                  formatTime(k),
                                a.match.venue,
                              ].join(', '),
                            ].join(' · '),
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                          if (narrow) ...[
                            const SizedBox(height: 4),
                            FixtureTag(a.place.label, tone: AccentTone.violet),
                          ],
                        ],
                      ),
                    ),
                    if (!narrow) ...[
                      const SizedBox(width: 8),
                      FixtureTag(a.place.label, tone: AccentTone.violet),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// My season on the deep blue card: three numbers, a gold line beside each.
class MySeasonCard extends StatelessWidget {
  const MySeasonCard({super.key, required this.season});

  final RefereeSeason season;

  @override
  Widget build(BuildContext context) {
    Widget number(int n, String words) => Expanded(
      child: Container(
        padding: const EdgeInsets.only(left: 10),
        decoration: const BoxDecoration(
          border: Border(
            left: BorderSide(color: AppColors.ghanaGold, width: 3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$n',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                height: 1.15,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              words,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 11.8,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
    return NavyCard(
      title: 'My season ${Season.label(Season.current)}',
      line: 'Matches you have done for GEDFA',
      onOpen: () => context.open(Routes.refereePlayed),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          number(season.done, season.done == 1 ? 'match done' : 'matches done'),
          const SizedBox(width: 8),
          number(season.asReferee, 'as referee'),
          const SizedBox(width: 8),
          number(season.other, season.otherWords),
        ],
      ),
    );
  }
}

// ---------- Match day ----------

/// "Your match day": the steps from now to the report.
class MatchDaySteps extends StatelessWidget {
  const MatchDaySteps({
    super.key,
    required this.appointment,
    required this.uid,
    required this.now,
  });

  final Appointment appointment;
  final String uid;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final f = appointment.match;
    final scheme = Theme.of(context).colorScheme;
    final border = dashboardBorder(context);
    final steps = matchDaySteps(appointment, uid, now);

    Widget step(int i, DayStep s) {
      final first = i == 0, last = i == steps.length - 1;
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 56,
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  s.when,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: first ? scheme.onSurface : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 9),
            // The dot, and the line down to the next one
            SizedBox(
              width: 16,
              child: Stack(
                alignment: Alignment.topCenter,
                clipBehavior: Clip.none, // the gold glow
                children: [
                  if (!last)
                    Positioned(
                      top: 14,
                      bottom: -4,
                      child: Container(width: 2, color: border),
                    ),
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsets.only(top: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: first ? AppColors.ghanaGold : scheme.surface,
                      border: Border.all(
                        color: first ? AppColors.ghanaGold : border,
                        width: 2.5,
                      ),
                      boxShadow: [
                        if (first)
                          BoxShadow(
                            color: AppColors.ghanaGold.withValues(alpha: 0.28),
                            spreadRadius: 4,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      s.detail,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (first) ...[
                      const SizedBox(height: 7),
                      DirectionsButton(venue: f.venue),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, s) in steps.indexed) step(i, s),
          _Buttons([
            FilledButton(
              onPressed: () => context.open(Routes.refereeMatch(f.id)),
              child: const OneLine(Text('Match details')),
            ),
          ]),
        ],
      ),
    );
  }
}

/// "With you today": the others, and Can't make it, which never goes away
/// before kick-off.
class WithYouToday extends ConsumerWidget {
  const WithYouToday({
    super.key,
    required this.appointment,
    required this.uid,
    required this.now,
  });

  final Appointment appointment;
  final String uid;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = appointment;
    final others = CrewRow.hasOthers(a.officials, uid);
    final may = maySayCantMakeIt(a.match, now);
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (others)
            CrewRow(officials: a.officials, uid: uid)
          else
            const Text(
              'Nobody else is appointed yet.',
              style: TextStyle(fontSize: 12.5),
            ),
          if (may) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: dashboardBorder(context)),
            const SizedBox(height: 11),
            Row(
              children: [
                Icon(
                  Icons.event_busy_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'Something came up? You can still say so today',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  style: _smallButton(context),
                  onPressed: () => askCantMakeIt(context, ref, a),
                  child: const Text(
                    "Can't make it",
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Where a match stands, on one card: the crests with the time or score,
/// a coloured box that says what it is, and the button for it.
class MatchStateCard extends StatelessWidget {
  const MatchStateCard({
    super.key,
    required this.fixture,
    required this.big,
    required this.small,
    required this.icon,
    required this.tone,
    required this.title,
    required this.detail,
    this.button,
  });

  final Fixture fixture;
  final String big;
  final String small;
  final IconData icon;
  final AccentTone tone;
  final String title;
  final String detail;
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Versus(fixture: fixture, big: big, small: small, mini: true),
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: tone.background(dark),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(icon, color: tone.foreground(dark)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        detail,
                        style: const TextStyle(fontSize: 12, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (button case final button?) _Buttons([button]),
        ],
      ),
    );
  }
}

Widget _go(BuildContext context, String label, IconData icon, String route) =>
    FilledButton.icon(
      onPressed: () => context.open(route),
      icon: Icon(icon, size: 20),
      label: OneLine(Text(label)),
    );

/// After "Can't make it": what I said, and the way to take it back.
class CantMakeItCard extends StatelessWidget {
  const CantMakeItCard({
    super.key,
    required this.appointment,
    required this.uid,
    required this.now,
  });

  final Appointment appointment;
  final String uid;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    final f = a.match;
    final kickoff = f.kickoffAt;
    final at = a.officials.cantMakeAt[uid];
    String day(DateTime d) => formatShortDate(d);
    final when = at == null
        ? ''
        : '${day(at) == day(now) ? formatTime(at) : formatDayMonthTime(at)} · ';
    return MatchStateCard(
      fixture: f,
      big: kickoff == null ? 'TBC' : formatTime(kickoff),
      small: kickoff == null
          ? 'Postponed'
          : day(kickoff) == day(now)
          ? 'today'
          : day(kickoff),
      icon: Icons.event_busy_rounded,
      tone: AccentTone.gold,
      title: "You said you can't make it",
      detail:
          '$when“${a.officials.cantMake[uid]}”. The FA knows and is finding '
          'somebody else',
      button: maySayCantMakeIt(f, now)
          ? ComeAfterAllButton(appointment: a)
          : null,
    );
  }
}

/// From the lock to kick-off: both team sheets are open.
class SheetsOpenCard extends ConsumerWidget {
  const SheetsOpenCard({
    super.key,
    required this.appointment,
    required this.now,
  });

  final Appointment appointment;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = appointment.match;
    var both = true;
    String side(FixtureSide s) {
      final sheet = ref.watch(teamSheetProvider((f.id, s.id)));
      if (sheet.value case final sheet?) {
        return '${s.shortName} ${sheet.playerCount} players';
      }
      // Not read is not the same as not saved
      if (sheet.hasError) return "${s.shortName} couldn't be read";
      if (sheet.isLoading) return '${s.shortName} …';
      both = false;
      return '${s.shortName} has no sheet';
    }

    final detail = '${side(f.home)} · ${side(f.away)}';
    final left = timeLeft(f.kickoffAt!, now);
    return MatchStateCard(
      fixture: f,
      big: '${left.hours}:${left.minutes.toString().padLeft(2, '0')}',
      small: 'to kick-off',
      icon: Icons.assignment_rounded,
      tone: both ? AccentTone.green : AccentTone.gold,
      title: both ? 'Both team sheets are open' : 'The team sheets are locked',
      detail: detail,
      button: _go(
        context,
        'See the team sheets',
        Icons.visibility_rounded,
        Routes.refereeMatch(f.id, at: MatchSpot.sheets),
      ),
    );
  }
}

/// The match is on: the live log's newest entry for those who may read it
/// (the referee, the 4th official and the commissioner).
class PlayingCard extends ConsumerWidget {
  const PlayingCard({
    super.key,
    required this.appointment,
    required this.uid,
    required this.now,
  });

  final Appointment appointment;
  final String uid;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = appointment;
    final f = a.match;
    final isReferee = a.place == OfficialPlace.referee;
    final reads =
        isReferee ||
        a.place == OfficialPlace.fourth ||
        a.place == OfficialPlace.commissioner;
    final log = reads ? ref.watch(liveLogProvider(f.id)).value : null;
    final keeper = liveLogPlace(a.officials);
    final mine = isLiveLogger(a.officials, uid);
    final on = log != null && !log.isEmpty;

    int? shirt(String teamId, String playerId) =>
        ref.watch(teamSheetProvider((f.id, teamId))).value?.numbers[playerId];

    final small = !on
        ? 'kicked off'
        : switch (log.stage) {
            LiveStage.halfTime => 'half-time',
            LiveStage.finished => 'full time',
            _ => switch (log.minuteAt(f, MatchClock.of(f), now)) {
              final m? => '$m min',
              null => 'playing',
            },
          };
    final keeps = keeper == null
        ? 'Nobody keeps a live log'
        : mine
        ? 'Log goals, cards and substitutions from the bench'
        : '${shortName(a.officials[keeper]!.name)} keeps the live log';

    return MatchStateCard(
      fixture: f,
      big: on ? _score(log, f) : formatTime(f.kickoffAt!),
      small: small,
      icon: Icons.timeline_rounded,
      tone: AccentTone.blue,
      title: mine
          ? 'You keep the live log'
          : on
          ? 'The live log is on'
          : 'The match is on',
      detail: (on ? lastLogged(log, f, shirt) : null) ?? keeps,
      button: mine
          ? _go(
              context,
              'Open the live log',
              Icons.timeline_rounded,
              Routes.refereeLiveLog(f.id),
            )
          : isReferee
          ? _go(
              context,
              'Open the timeline',
              Icons.timeline_rounded,
              Routes.refereeMatchReport(f.id),
            )
          : _go(
              context,
              'Match details',
              Icons.sports_rounded,
              Routes.refereeMatch(f.id),
            ),
    );
  }
}

// ---------- After the match ----------

/// A match report I still have to send, or that came back ([returned]: the
/// FA's reason).
class ReportToWriteCard extends ConsumerWidget {
  const ReportToWriteCard({
    super.key,
    required this.fixture,
    required this.now,
    this.duty,
    this.returned,
  });

  final Fixture fixture;
  final DateTime now;
  final ReportDuty? duty;
  final String? returned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final d = duty;
    final back = returned;
    final late_ = d != null && d.isLate(now);
    final score = f.result == null
        ? _score(ref.watch(liveLogProvider(f.id)).value, f)
        : scoreText(f.result!.score);
    String due() {
      final at = d!.dueAt;
      return '${formatShortDate(at).substring(0, 3)} ${formatTime(at)}';
    }

    return MatchStateCard(
      fixture: f,
      big: score,
      small: 'full time',
      icon: Icons.history_edu_rounded,
      tone: late_ ? AccentTone.red : AccentTone.gold,
      title: back != null
          ? 'Your match report came back'
          : late_
          ? 'Your match report is late'
          : 'Match report to write',
      detail: back != null
          ? '“$back”'
          : late_
          ? 'It was due ${due()} · ${d.left(now)}. You can still send it'
          : 'Send it by ${due()} · ${d!.left(now)}',
      button: _go(
        context,
        back != null ? 'Correct the report' : 'Write the report',
        Icons.history_edu_rounded,
        Routes.refereeMatchReport(f.id),
      ),
    );
  }
}

/// Sent: the FA is checking it.
class ReportSentCard extends ConsumerWidget {
  const ReportSentCard({super.key, required this.fixture, required this.now});

  final Fixture fixture;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final at = ref.watch(sentReportProvider(f.id)).value?.signedAt;
    return MatchStateCard(
      fixture: f,
      big: scoreText(f.result!.score),
      small: at == null
          ? 'sent'
          : formatShortDate(at) == formatShortDate(now)
          ? 'sent ${formatTime(at)}'
          : 'sent ${formatDayMonth(at)}',
      icon: Icons.hourglass_top_rounded,
      tone: AccentTone.grey,
      title: 'Sent. The FA is checking it',
      detail: 'If it comes back, it shows here in gold',
      button: FilledButton.tonal(
        onPressed: () => context.open(Routes.refereeMatchReport(f.id)),
        child: const OneLine(Text('See my report')),
      ),
    );
  }
}
