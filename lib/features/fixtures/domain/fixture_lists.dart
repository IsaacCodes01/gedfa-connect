import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/league_glance.dart';

/// The three lists of the Fixtures dropdown (MT-f, mockup MT4b), on the FA's
/// and the team's Fixtures tab. It opens on [coming] every time.
enum FixtureList {
  /// Not played yet (a match still on counts), soonest first.
  coming('Coming up', 'Coming up', 'Not played yet, soonest first'),

  /// Played, newest first, by matchday.
  results('Results', 'Results', 'Played, newest first'),

  /// Postponed and cancelled matches, with the reason.
  off('Postponed', 'Postponed and cancelled', 'With the reason');

  const FixtureList(this.short, this.label, this.line);

  /// On the pill ("Postponed").
  final String short;

  /// In the menu ("Postponed and cancelled").
  final String label;
  final String line;

  /// Which list [f] is in at [now].
  static FixtureList of(Fixture f, DateTime now) {
    if (f.isPostponed || f.isCancelled) return off;
    return f.isPlayed(now) ? results : coming;
  }

  /// [all] in this list, in its order: Coming up soonest first, Results
  /// newest first, Postponed and cancelled by matchday.
  List<Fixture> pick(List<Fixture> all, DateTime now) {
    final out = [
      for (final f in all)
        if (of(f, now) == this) f,
    ];
    switch (this) {
      case coming:
        out.sort((a, b) => a.kickoffAt!.compareTo(b.kickoffAt!));
      case results:
        out.sort((a, b) => b.kickoffAt!.compareTo(a.kickoffAt!));
      case off:
        out.sort((a, b) => a.round.compareTo(b.round));
    }
    return out;
  }
}

/// How far a matchday is (the matchday dropdown's number square).
enum MatchdayState { played, next, later }

/// One line of the matchday dropdown: "Matchday 4 · Sat 9 – Sun 10 Jan ·
/// next".
class MatchdayChoice {
  const MatchdayChoice({
    required this.round,
    required this.dates,
    required this.state,
  });

  final int round;

  /// "Sat 9 – Sun 10 Jan", or "Date to come" (only postponed matches).
  final String dates;
  final MatchdayState state;

  /// Every matchday in [all], in order: played when all its scheduled
  /// matches are played, next = the first with a match still to play.
  static List<MatchdayChoice> of(List<Fixture> all, DateTime now) {
    final rounds = {for (final f in all) f.round}.toList()..sort();
    var nextFound = false;
    return [
      for (final round in rounds)
        () {
          final dated = [
            for (final f in all)
              if (f.round == round && !f.isCancelled && f.kickoffAt != null) f,
          ];
          final toPlay = dated.any((f) => f.isScheduled && !f.isPlayed(now));
          final played =
              !toPlay && dated.any((f) => f.isScheduled && f.isPlayed(now));
          final MatchdayState state;
          if (played) {
            state = MatchdayState.played;
          } else if (toPlay && !nextFound) {
            nextFound = true;
            state = MatchdayState.next;
          } else {
            state = MatchdayState.later;
          }
          return MatchdayChoice(
            round: round,
            dates: dated.isEmpty ? 'Date to come' : matchdayDates(dated),
            state: state,
          );
        }(),
    ];
  }
}
