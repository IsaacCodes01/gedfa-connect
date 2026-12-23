import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/swipe_cards.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/list_dropdowns.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/next_match_hero.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/domain/referee_matches.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

// S11d (Isaac, 23 Dec 2026, mockup S11d): the pieces of the referee's
// Matches dashboard: the next-match card, the two dropdowns and the
// calendar's place mark.

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// My next match: the team Fixtures' deep blue card (teal on match day),
/// both crests, kick-off and the ground; three glass boxes: my place (opens
/// the match), how many this week, how many done this season (opens
/// Played).
class RefereeNextHero extends StatelessWidget {
  const RefereeNextHero({
    super.key,
    required this.appointment,
    required this.now,
    required this.thisWeek,
    required this.done,
    this.onTap,
    this.onDone,
  });

  final Appointment appointment;
  final DateTime now;
  final int thisWeek;
  final int done;
  final VoidCallback? onTap;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final f = appointment.match;
    final kickoff = f.kickoffAt?.toLocal();
    final today = kickoff != null && _sameDay(kickoff, now.toLocal());
    final started = kickoff != null && !kickoff.isAfter(now);
    final juvenile = f.ageGroup != null;
    final group = f.ageGroup == null ? '' : '${f.ageGroup!.label} · ';
    const white = TextStyle(color: Colors.white);
    final soft = white.copyWith(fontSize: 10.5, color: Colors.white70);
    final colours = !today
        ? AppColors.heroGradient
        : juvenile
        ? AppColors.todayVioletGradient
        : AppColors.todayGradient;

    Widget side(FixtureSide s) => Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              color: AppColors.glassWhite,
              shape: BoxShape.circle,
            ),
            child: FixtureCrest(side: s, size: 44),
          ),
          const SizedBox(height: 5),
          Text(
            s.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: white.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );

    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colours,
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -60,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                  width: 24,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (today) ...[const LiveDot(), const SizedBox(width: 6)],
                    Expanded(
                      child: Text(
                        '${today ? 'Match day today' : 'Your next match'} · '
                        '${f.competitionLabel} · ${group}Matchday ${f.round}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    side(f.home),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              kickoff == null
                                  ? 'TBC'
                                  : !today
                                  ? formatTime(kickoff)
                                  : started
                                  ? 'Under way'
                                  : timeToKickoff(kickoff, now),
                              style: white.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (kickoff != null)
                            Text(
                              !today
                                  ? formatShortDate(kickoff)
                                  : started
                                  ? 'kicked off ${formatTime(kickoff)}'
                                  : 'to kick-off · ${formatTime(kickoff)}',
                              style: soft,
                            ),
                          const SizedBox(height: 4),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 110),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.glassWhite,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                f.venue.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: white.copyWith(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    side(f.away),
                  ],
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: HeroGlass(
                          key: const ValueKey('heroPlace'),
                          top: Text(appointment.place.label),
                          word: 'your place ›',
                          onTap: onTap,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: HeroGlass(
                          top: Text('$thisWeek'),
                          word: 'this week',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: HeroGlass(
                          key: const ValueKey('heroDone'),
                          top: Text('$done'),
                          word: 'done this season ›',
                          onTap: onDone,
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

    return Semantics(
      button: onTap != null,
      label:
          '${today ? 'Match day today' : 'Your next match'}: ${f.home.name} '
          'versus ${f.away.name}, '
          '${kickoff == null ? 'date to come' : '${formatShortDate(kickoff)} ${formatTime(kickoff)}'}'
          ', ${f.venue}, you are ${appointment.place.label}',
      child: GestureDetector(onTap: onTap, child: card),
    );
  }
}

/// The two pills under the summary card (Isaac: dropdowns, not pills on
/// the page): the list ("Coming up 4 ▾") and the filter ("Any match ▾";
/// Competition only when I have both, My place only the places I was
/// given). A chosen filter turns its pill navy and names it.
class RefereeListDropdowns extends StatelessWidget {
  const RefereeListDropdowns({
    super.key,
    required this.matches,
    required this.list,
    required this.onList,
    required this.filter,
    required this.onFilter,
  });

  final RefereeMatches matches;
  final RefereeList list;
  final ValueChanged<RefereeList> onList;
  final RefereeFilter filter;
  final ValueChanged<RefereeFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final competitions = matches.competitions;

    final listMenu = MenuAnchor(
      style: dropdownMenuStyle(context),
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        for (final l in RefereeList.values)
          DropdownMenuLine(
            key: ValueKey('refList-${l.name}'),
            on: l == list,
            leading: MenuSquare(
              colour: switch (l) {
                RefereeList.coming => AppColors.deepBlue,
                RefereeList.played => AppColors.greenInk,
                RefereeList.all => AppColors.violetInk,
              },
              child: Icon(
                switch (l) {
                  RefereeList.coming => Icons.event_available_rounded,
                  RefereeList.played => Icons.scoreboard_rounded,
                  RefereeList.all => Icons.list_rounded,
                },
                size: 18,
                color: Colors.white,
              ),
            ),
            title: l.label,
            line: l.line,
            count: matches.count(l),
            onPressed: () => onList(l),
          ),
      ],
      builder: (context, menu, _) => DropdownPill(
        key: const ValueKey('refListPill'),
        open: menu.isOpen,
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        fill: scheme.surface,
        ink: scheme.primary,
        line: scheme.primary,
        semantics: 'List: ${list.label}, ${matches.count(list)}. Change list',
        children: [
          Flexible(
            child: Text(
              list.short,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: dark ? AppColors.darkNavPill : AppColors.navPill,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '${matches.count(list)}',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );

    final set = filter.isSet;
    final (fill, ink, line) = set
        ? (dark
              ? (AppColors.ghanaGold, AppColors.navy, AppColors.ghanaGold)
              : (AppColors.navy, Colors.white, AppColors.navy))
        : (
            scheme.surface,
            scheme.onSurface,
            dark ? AppColors.darkCardBorder : AppColors.cardBorder,
          );
    final filterMenu = MenuAnchor(
      style: dropdownMenuStyle(context, maxHeight: 420),
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        if (competitions.length > 1) ...[
          const DropdownGroupTitle('Competition'),
          DropdownMenuLine(
            key: const ValueKey('refComp-both'),
            on: filter.competition == null,
            title: 'Both',
            onPressed: () => onFilter(filter.withCompetition(null)),
          ),
          for (final c in competitions)
            DropdownMenuLine(
              key: ValueKey('refComp-${c.name}'),
              on: filter.competition == c,
              title: c.label,
              onPressed: () => onFilter(filter.withCompetition(c)),
            ),
        ],
        const DropdownGroupTitle('My place'),
        DropdownMenuLine(
          key: const ValueKey('refPlace-any'),
          on: filter.place == null,
          title: 'Any place',
          onPressed: () => onFilter(filter.withPlace(null)),
        ),
        for (final p in matches.places)
          DropdownMenuLine(
            key: ValueKey('refPlace-${p.name}'),
            on: filter.place == p,
            title: p.label,
            onPressed: () => onFilter(filter.withPlace(p)),
          ),
      ],
      builder: (context, menu, _) => DropdownPill(
        key: const ValueKey('refFilterPill'),
        open: menu.isOpen,
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        fill: fill,
        ink: ink,
        line: line,
        semantics: 'Filter: ${filter.label}. Change',
        children: [
          Icon(Icons.filter_list_rounded, size: 17, color: ink),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              filter.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );

    return Row(
      children: [
        Expanded(child: listMenu),
        const SizedBox(width: 8),
        Expanded(child: filterMenu),
      ],
    );
  }
}

/// My place on a calendar day: a violet pill ("R", "A1", "4th", "C"),
/// grey once the match is played.
class PlaceMark extends StatelessWidget {
  const PlaceMark({super.key, required this.place, required this.played});

  final OfficialPlace place;
  final bool played;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: played
            ? (dark ? AppColors.darkTrack : AppColors.track)
            : AppColors.violetInk,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        placeMark(place),
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: played ? scheme.onSurfaceVariant : Colors.white,
        ),
      ),
    );
  }
}

/// Under the referee's calendar: what the marks mean.
class PlaceMarkLegend extends StatelessWidget {
  const PlaceMarkLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? AppColors.darkVioletInk : AppColors.violetInk;
    Widget item(String mark, String words) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$mark ',
            style: TextStyle(fontWeight: FontWeight.w800, color: ink),
          ),
          TextSpan(text: words),
        ],
      ),
      style: TextStyle(fontSize: 11, color: muted),
    );
    return ExcludeSemantics(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          item('R', 'Referee'),
          item('A1 A2', 'Assistant'),
          item('4th', '4th official'),
          item('C', 'Commissioner'),
          Text('grey = played', style: TextStyle(fontSize: 11, color: muted)),
        ],
      ),
    );
  }
}

/// "Division" or "Juvenile U15" for the heading's pill.
String competitionWords(Appointment a) {
  final f = a.match;
  return f.category == Competition.division
      ? 'Division'
      : 'Juvenile${f.ageGroup == null ? '' : ' ${f.ageGroup!.label}'}';
}
