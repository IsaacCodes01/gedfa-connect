import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

// HT2 (mockup ht-home-screens.html, Referee): what the referee's Home says.
// Pure, like a recipe card: no screen and no Firestore in here.

/// Where my next match stands now.
enum MatchStage {
  /// Another day.
  ahead,

  /// Today, before the team sheets open to me.
  today,

  /// Both sheets are locked and open to me; not kicked off yet.
  sheetsOpen,

  /// From kick-off until it counts as played.
  playing;

  static MatchStage of(Fixture f, DateTime now) {
    final kickoff = f.kickoffAt?.toLocal();
    if (kickoff == null || !f.isScheduled) return ahead;
    if (!now.isBefore(kickoff)) return playing;
    if (f.lockedViewsOpen(now)) return sheetsOpen;
    final n = now.toLocal();
    return kickoff.year == n.year &&
            kickoff.month == n.month &&
            kickoff.day == n.day
        ? today
        : ahead;
  }
}

/// "Can't make it", and taking it back, work until kick-off (Isaac, 26 Dec
/// 2026: no earlier last moment).
bool maySayCantMakeIt(Fixture f, DateTime now) =>
    !f.isCancelled && (f.kickoffAt == null || now.isBefore(f.kickoffAt!));

/// My season: the matches I have done.
class RefereeSeason {
  const RefereeSeason({
    required this.done,
    required this.asReferee,
    required this.asCommissioner,
  });

  factory RefereeSeason.of(List<Appointment> played) => RefereeSeason(
    done: played.length,
    asReferee: played.where((a) => a.place == OfficialPlace.referee).length,
    asCommissioner: played
        .where((a) => a.place == OfficialPlace.commissioner)
        .length,
  );

  final int done;
  final int asReferee;
  final int asCommissioner;

  /// Everything else, so the three numbers always add up.
  int get other => done - asReferee;
  String get otherWords => asCommissioner == 0
      ? 'as assistant or 4th'
      : 'as assistant, 4th or commissioner';
}

/// One step of "Your match day".
typedef DayStep = ({String when, String title, String detail});

/// The steps from now to the report, before the sheets open (the first one
/// is now).
List<DayStep> matchDaySteps(Appointment a, String uid, DateTime now) {
  final f = a.match;
  final o = a.officials;
  final kickoff = f.kickoffAt!;
  final others = o.places.values.where((p) => p.uid != uid).length;

  /// "K. Arthur checks", or "You check"
  String? does(OfficialPlace? place, String they, String you) =>
      switch (place == null ? null : o[place]) {
        null => null,
        final who when who.uid == uid => 'You $you',
        final who => '${shortName(who.name)} $they',
      };
  // A referee alone does both (4d8)
  final checks = does(
    o.commissionerDuty?.place,
    'checks the players',
    'check the players',
  );
  final log = does(liveLogPlace(o), 'keeps the live log', 'keep the live log');
  final report = does(
    OfficialPlace.referee,
    'sends the match report',
    'send the match report',
  );
  final mine = a.place == OfficialPlace.referee;
  return [
    (
      when: 'Now',
      title: 'Go to ${f.venue}',
      detail: switch (others) {
        0 => 'You are the only official on this match so far',
        1 => 'You and 1 other are on this match',
        _ => 'You and $others others are on this match',
      },
    ),
    (
      when: formatTime(f.lockAt!),
      title: 'Both team sheets open to you',
      detail:
          '${_inWords(f.lockAt!.difference(now))}, with player IDs'
          '${checks == null ? '' : '. $checks'}',
    ),
    (
      when: formatTime(kickoff),
      title: 'Kick-off',
      detail: log ?? 'Nobody keeps a live log',
    ),
    (
      when: 'After',
      title: mine ? 'Your match report' : 'The match report',
      detail: mine
          ? 'Send it by ${formatShortDate(SentReport.dueAt(f))}, '
                '${formatTime(SentReport.dueAt(f))}'
          : report ?? 'No referee is appointed yet',
    ),
  ];
}

/// "In 1 hour", "In 45 min", "In 2 h 10 min"
String _inWords(Duration left) {
  final minutes = (left.inSeconds / 60).ceil().clamp(1, 24 * 60);
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) return 'In $m min';
  if (m == 0) return h == 1 ? 'In 1 hour' : 'In $h hours';
  return 'In $h h $m min';
}

/// Whole hours and minutes left, a started minute counted: 2 h 00 at 1:00
/// for 3:00 pm.
({int hours, int minutes}) timeLeft(DateTime to, DateTime now) {
  final m = (to.difference(now).inSeconds / 60).ceil().clamp(0, 99 * 60);
  return (hours: m ~/ 60, minutes: m % 60);
}

/// "N. Boateng logged a goal, OJO 9, 14'": the newest entry, or null.
/// [shirt] gives a player's number in this match.
String? lastLogged(
  LiveLog log,
  Fixture f,
  int? Function(String teamId, String playerId) shirt,
) {
  MatchEvent? last;
  for (final e in log.events.values) {
    if (last == null || e.at > last.at || (e.at == last.at && e.id > last.id)) {
      last = e;
    }
  }
  if (last == null) return null;
  final what = switch (last.type) {
    MatchEventType.goal => last.goal == GoalKind.own ? 'an own goal' : 'a goal',
    MatchEventType.card =>
      last.card == CardColour.red ? 'a red card' : 'a yellow card',
    MatchEventType.sub => 'a substitution',
    MatchEventType.miss => 'a missed penalty',
  };
  final side = last.teamId == f.home.id ? f.home : f.away;
  final number = shirt(last.teamId, last.playerId);
  return '${log.byName.isEmpty ? 'The bench' : shortName(log.byName)} logged '
      '$what, ${side.shortName}${number == null ? '' : ' $number'}, '
      '${last.minuteText}';
}
