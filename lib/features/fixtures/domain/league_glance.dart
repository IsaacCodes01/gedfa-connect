import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// How a match's officials stand (MT-d match card): all five places set,
/// some set with a referee, or no referee yet.
enum OfficialsState { set, part, noReferee }

/// How [officials] (a match's appointments, null = none) stand.
OfficialsState officialsStateOf(MatchOfficials? officials) {
  if (officials == null || !officials.hasReferee) {
    return OfficialsState.noReferee;
  }
  return officials.count >= OfficialPlace.values.length
      ? OfficialsState.set
      : OfficialsState.part;
}

/// What the FA's Fixtures cards say about one league (MT-d, mockup MT4 and
/// MT4e): the season card ("Matchday 4 of 18", matches, played, postponed,
/// no referee) and, on a match day, the Today card. Pure: give it the
/// league's matches, the season's officials and the time.
class LeagueGlance {
  const LeagueGlance({
    required this.matches,
    required this.played,
    required this.postponed,
    required this.noReferee,
    required this.lastRound,
    required this.nextRound,
    required this.nextDates,
    required this.firstNoReferee,
    required this.today,
    required this.todayPostponed,
    required this.todayNoReferee,
    required this.firstTodayNoReferee,
  });

  /// Every match, less the postponed and cancelled ones.
  final int matches;

  /// Matches whose kick-off has passed.
  final int played;
  final int postponed;

  /// Matches still to play with no referee yet.
  final int noReferee;

  /// The league's last matchday (the "of 18").
  final int lastRound;

  /// The matchday being played next (today's counts), or null when every
  /// match is played.
  final int? nextRound;

  /// "Sat 9 – Sun 10 Jan": the next matchday's days.
  final String? nextDates;

  /// The first match still to play with no referee (its matchday opens
  /// when "no referee ›" is tapped).
  final Fixture? firstNoReferee;

  /// Today's matches in kick-off order (not the postponed ones).
  final List<Fixture> today;

  /// Postponed matches of today's matchday.
  final int todayPostponed;
  final int todayNoReferee;

  /// Today's first match with no referee.
  final Fixture? firstTodayNoReferee;

  bool get isMatchDay => today.isNotEmpty;
  DateTime? get firstKickoff => today.isEmpty ? null : today.first.kickoffAt;
  int? get todayRound => today.isEmpty ? null : today.first.round;

  static LeagueGlance of(
    List<Fixture> league,
    Map<String, MatchOfficials> officials,
    DateTime now,
  ) {
    final local = now.toLocal();
    final startOfToday = DateTime(local.year, local.month, local.day);
    final endOfToday = startOfToday.add(const Duration(days: 1));
    final scheduled = [
      for (final f in league)
        if (f.isScheduled && f.kickoffAt != null) f,
    ]..sort((a, b) => a.kickoffAt!.compareTo(b.kickoffAt!));

    bool isToday(Fixture f) {
      final k = f.kickoffAt!.toLocal();
      return !k.isBefore(startOfToday) && k.isBefore(endOfToday);
    }

    // Still to play: from today on (today's matches count until tomorrow)
    final coming = [
      for (final f in scheduled)
        if (!f.kickoffAt!.toLocal().isBefore(startOfToday)) f,
    ];
    final noRef = [
      for (final f in coming)
        if (officialsStateOf(officials[f.id]) == OfficialsState.noReferee) f,
    ];
    final nextRound = coming.isEmpty ? null : coming.first.round;
    final today = [
      for (final f in scheduled)
        if (isToday(f)) f,
    ];
    final todayNoRef = [
      for (final f in today)
        if (officialsStateOf(officials[f.id]) == OfficialsState.noReferee) f,
    ];
    final todayRound = today.isEmpty ? null : today.first.round;

    return LeagueGlance(
      matches: scheduled.length,
      played: scheduled.where((f) => f.kickoffAt!.isBefore(now)).length,
      postponed: league.where((f) => f.isPostponed).length,
      noReferee: noRef.length,
      lastRound: league.fold(0, (m, f) => f.round > m ? f.round : m),
      nextRound: nextRound,
      nextDates: nextRound == null
          ? null
          : matchdayDates([
              for (final f in coming)
                if (f.round == nextRound) f,
            ]),
      firstNoReferee: noRef.firstOrNull,
      today: today,
      todayPostponed: todayRound == null
          ? 0
          : league.where((f) => f.isPostponed && f.round == todayRound).length,
      todayNoReferee: todayNoRef.length,
      firstTodayNoReferee: todayNoRef.firstOrNull,
    );
  }
}

/// "Sat 14 Nov" or "Sat 14 – Sun 15 Nov": the days of a matchday's
/// matches (each must have a kick-off).
String matchdayDates(List<Fixture> list) {
  final days = [for (final f in list) f.kickoffAt!]..sort();
  final first = formatShortDate(days.first);
  final last = formatShortDate(days.last);
  if (first == last) return first;
  final a = first.split(' ');
  final b = last.split(' ');
  // Same month: "Sat 14 – Sun 15 Nov"
  return a.last == b.last ? '${a[0]} ${a[1]} – $last' : '$first – $last';
}
