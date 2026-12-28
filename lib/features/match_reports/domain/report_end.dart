import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';

/// How the match ended (4a3, mockup RP3). When it didn't finish, the FA
/// decides the result (Isaac, 24 Dec 2026).
enum MatchEnding {
  fullTime('Full time', 'The score on the timeline stands'),
  abandoned('Abandoned', 'It started but could not finish'),
  noShow("A team didn't turn up", null),
  walkover('Walkover', 'A team refused to play or to go on');

  const MatchEnding(this.label, this.help);

  final String label;
  final String? help;

  bool get asksTeam => this == noShow || this == walkover;
  bool get asksMinute => this == abandoned || this == walkover;
}

/// A cup match level after 90 minutes: what came next.
enum AfterNinety {
  extraTime('Extra time'),
  penalties('Straight to penalties'),
  neither('Neither: it ended level');

  const AfterNinety(this.label);

  final String label;
}

enum ReportTime {
  kickOff('Kick-off'),

  /// The first half ended.
  halfTime('Half-time'),
  secondHalf('Second half'),
  finalWhistle('Final whistle');

  const ReportTime(this.label);

  final String label;
}

T? _byName<T extends Enum>(List<T> values, Object? name) =>
    values.where((v) => v.name == name).firstOrNull;

/// Everything after the timeline: how it ended, penalties, the times, the
/// incidents and the notes. Kept in the same draft as the events.
class ReportEnd {
  const ReportEnd({
    this.ending = MatchEnding.fullTime,
    this.teamId,
    this.reason,
    this.minute,
    this.afterNinety,
    this.awayKicksFirst = false,
    this.kicks = const [],
    this.times = const {},
    this.incidents = const [],
    this.ownIncident,
    this.notes = '',
    this.sheetPhotoUrl,
  });

  /// [teamId] when neither team turned up.
  static const bothTeams = 'both';

  final MatchEnding ending;

  /// The team that didn't turn up, or refused.
  final String? teamId;

  /// Picked or typed; '' while "Type your own" is still empty.
  final String? reason;

  /// The minute it stopped.
  final int? minute;

  final AfterNinety? afterNinety;

  /// The shoot-out, kick by kick, the two teams in turn: true = scored.
  final bool awayKicksFirst;
  final List<bool> kicks;

  final Map<ReportTime, DateTime> times;

  /// Only the FA sees these.
  final List<String> incidents;

  /// A typed incident: null = not ticked.
  final String? ownIncident;
  final String notes;

  /// The photo of the signed team sheet, once it is uploaded (4b3). For the
  /// FA only.
  final String? sheetPhotoUrl;

  bool get finished => ending == MatchEnding.fullTime;

  /// False for a match nobody started: a team didn't come, or refused to
  /// start. Nothing of it counts for the players.
  bool get kickedOff => switch (ending) {
    MatchEnding.noShow => false,
    MatchEnding.walkover => (minute ?? 0) > 0,
    _ => true,
  };

  /// Another ending starts clean: the team and the reason belong to the
  /// one before.
  ReportEnd withEnding(MatchEnding e) => ReportEnd(
    ending: e,
    minute: e == MatchEnding.walkover ? 0 : null,
    afterNinety: afterNinety,
    awayKicksFirst: awayKicksFirst,
    kicks: kicks,
    times: times,
    incidents: incidents,
    ownIncident: ownIncident,
    notes: notes,
    sheetPhotoUrl: sheetPhotoUrl,
  );

  /// The minute as typed; null = not a number yet.
  ReportEnd withMinute(int? minute) => _copy(minute: () => minute);
  ReportEnd withSheetPhoto(String? url) => _copy(sheetPhotoUrl: () => url);
  ReportEnd withOwnIncident(String? text) => _copy(ownIncident: () => text);

  ReportEnd copyWith({
    String? teamId,
    String? reason,
    AfterNinety? afterNinety,
    bool? awayKicksFirst,
    List<bool>? kicks,
    Map<ReportTime, DateTime>? times,
    List<String>? incidents,
    String? notes,
  }) => _copy(
    teamId: teamId,
    reason: reason,
    afterNinety: afterNinety,
    awayKicksFirst: awayKicksFirst,
    kicks: kicks,
    times: times,
    incidents: incidents,
    notes: notes,
  );

  ReportEnd _copy({
    String? teamId,
    String? reason,
    int? Function()? minute,
    AfterNinety? afterNinety,
    bool? awayKicksFirst,
    List<bool>? kicks,
    Map<ReportTime, DateTime>? times,
    List<String>? incidents,
    String? Function()? ownIncident,
    String? notes,
    String? Function()? sheetPhotoUrl,
  }) => ReportEnd(
    ending: ending,
    teamId: teamId ?? this.teamId,
    reason: reason ?? this.reason,
    minute: minute == null ? this.minute : minute(),
    afterNinety: afterNinety ?? this.afterNinety,
    awayKicksFirst: awayKicksFirst ?? this.awayKicksFirst,
    kicks: kicks ?? this.kicks,
    times: times ?? this.times,
    incidents: incidents ?? this.incidents,
    ownIncident: ownIncident == null ? this.ownIncident : ownIncident(),
    notes: notes ?? this.notes,
    sheetPhotoUrl: sheetPhotoUrl == null ? this.sheetPhotoUrl : sheetPhotoUrl(),
  );

  /// What is still missing on "How it ended", or null.
  String? problem(MatchClock clock) {
    if (finished) return null;
    if (ending.asksTeam && teamId == null) return 'Choose the team';
    if ((reason ?? '').trim().isEmpty) return 'Pick or type a reason';
    if (ending.asksMinute) {
      final m = minute, first = ending == MatchEnding.walkover ? 0 : 1;
      if (m == null || m < first || m > clock.last) {
        return 'The minute goes from $first to ${clock.last}';
      }
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
    'ending': ending.name,
    'teamId': ?teamId,
    'reason': ?reason,
    'minute': ?minute,
    'afterNinety': ?afterNinety?.name,
    if (awayKicksFirst) 'awayKicksFirst': true,
    if (kicks.isNotEmpty) 'kicks': kicks,
    'times': {
      for (final t in times.entries) t.key.name: t.value.toIso8601String(),
    },
    if (incidents.isNotEmpty) 'incidents': incidents,
    'ownIncident': ?ownIncident,
    if (notes.isNotEmpty) 'notes': notes,
    'sheetPhotoUrl': ?sheetPhotoUrl,
  };

  static ReportEnd fromMap(Object? m) {
    if (m is! Map) return const ReportEnd();
    return ReportEnd(
      ending: _byName(MatchEnding.values, m['ending']) ?? MatchEnding.fullTime,
      teamId: m['teamId'] as String?,
      reason: m['reason'] as String?,
      minute: m['minute'] as int?,
      afterNinety: _byName(AfterNinety.values, m['afterNinety']),
      awayKicksFirst: m['awayKicksFirst'] == true,
      kicks: [...(m['kicks'] as List? ?? const []).whereType<bool>()],
      times: {
        for (final t in ReportTime.values)
          t: ?DateTime.tryParse('${(m['times'] as Map? ?? const {})[t.name]}'),
      },
      incidents: [...(m['incidents'] as List? ?? const []).whereType<String>()],
      ownIncident: m['ownIncident'] as String?,
      notes: m['notes'] as String? ?? '',
      sheetPhotoUrl: m['sheetPhotoUrl'] as String?,
    );
  }
}

/// A penalty shoot-out: five kicks each, stopped as soon as one team can't
/// be caught; then one each until they differ.
class Shootout {
  const Shootout(this.kicks, {this.awayFirst = false});

  final List<bool> kicks;
  final bool awayFirst;

  /// Whose kick is next: the home team's?
  bool get homeIsNext => kicks.length.isEven != awayFirst;

  List<bool> of({required bool home}) => [
    for (final (i, k) in kicks.indexed)
      if ((i.isEven != awayFirst) == home) k,
  ];

  int score({required bool home}) => of(home: home).where((k) => k).length;

  bool get isOver {
    final h = of(home: true).length, a = of(home: false).length;
    final hs = score(home: true), as = score(home: false);
    if (h >= 5 && a >= 5) return h == a && hs != as;
    return hs > as + (5 - a).clamp(0, 5) || as > hs + (5 - h).clamp(0, 5);
  }

  /// The home team won; null while it isn't over.
  bool? get homeWon => isOver ? score(home: true) > score(home: false) : null;

  /// "Kick 3": the pair being taken.
  int get round => kicks.length ~/ 2 + 1;
}

extension ReportEnding on MatchReport {
  bool levelAt(int minute) {
    final (h, a) = score(upTo: minute);
    return h == a;
  }

  bool get playedExtraTime =>
      end.finished && end.afterNinety == AfterNinety.extraTime;

  /// A cup match that has to say what came after 90 minutes.
  bool needsAfterNinety({required bool cup, required MatchClock clock}) =>
      cup && end.finished && end.afterNinety == null && levelAt(clock.half * 2);

  bool goesToPenalties({required bool cup, required MatchClock clock}) =>
      cup &&
      end.finished &&
      switch (end.afterNinety) {
        AfterNinety.penalties => levelAt(clock.half * 2),
        AfterNinety.extraTime => levelAt(clock.half * 2 + 30),
        _ => false,
      };

  Shootout get shootout => Shootout(end.kicks, awayFirst: end.awayKicksFirst);

  /// How many halves were played to the end, when the match didn't finish.
  int? halvesBeforeStop(MatchClock clock) => switch (end.ending) {
    MatchEnding.fullTime => null,
    MatchEnding.noShow => 0,
    _ => clock.edges.where((e) => e <= (end.minute ?? 0)).length,
  };
}

/// One line of the last check: right, or still to do.
class ReportCheck {
  const ReportCheck(this.text, {this.ok = true, this.isHere = false});

  final String text;
  final bool ok;

  /// Put right on the same page (the times, an incident).
  final bool isHere;
}

/// The last look before the report is saved (mockup RP4). It only tells:
/// the referee can always save and come back.
List<ReportCheck> reportChecks(
  MatchReport r, {
  required Fixture fixture,
  required MatchClock clock,
  required int subsBase,
}) {
  final end = r.end;
  String team(String id) => id == ReportEnd.bothTeams
      ? 'Both teams'
      : (id == r.homeId ? fixture.home : fixture.away).name;
  String short(String id) =>
      (id == r.homeId ? fixture.home : fixture.away).shortName;
  final out = <ReportCheck>[];
  void good(String t) => out.add(ReportCheck(t));
  void todo(String t, {bool here = false}) =>
      out.add(ReportCheck(t, ok: false, isHere: here));

  final missing = end.problem(clock);
  final reason = end.reason?.trim();
  if (missing != null) {
    todo('${end.ending.label}: ${missing.toLowerCase()}');
  } else {
    switch (end.ending) {
      case MatchEnding.fullTime:
        break;
      case MatchEnding.abandoned:
        good("Abandoned at ${end.minute}': $reason");
      case MatchEnding.noShow:
        good("${team(end.teamId!)} didn't turn up: $reason");
      case MatchEnding.walkover:
        good("Walkover, ${team(end.teamId!)}, ${end.minute}': $reason");
    }
  }
  if (end.ending == MatchEnding.noShow) {
    if (r.events.isNotEmpty) {
      todo("The timeline has entries, but the match wasn't played");
    }
    return out;
  }

  final (home, away) = r.score();
  final goals = r.events.any((e) => e.isGoal);
  good(
    'Score $home–$away${end.finished ? '' : ' when it stopped'}'
    '${goals ? ', and every goal has a scorer' : ''}',
  );

  for (final e in r.timeline) {
    final who =
        '${short(e.teamId)} '
        "${r.squad(e.teamId).player(e.playerId)?.number ?? r.personText(e.teamId, e.playerId)}, "
        '${e.minuteText}';
    if (r.needsReason(e)) {
      todo(
        '$who: the ${e.card == CardColour.red ? 'red' : 'yellow'} card needs '
        'a reason',
      );
    }
    final problem = r.problemOf(e, clock: clock, subsBase: subsBase);
    if (problem != null) todo('${e.minuteText}: $problem');
    if (!end.finished && end.minute != null && e.minute > end.minute!) {
      todo("$who: after the match stopped at ${end.minute}'");
    }
  }
  if (r.events.any((e) => e.isCard) && r.reasonsMissing == 0) {
    good('Every card has a reason');
  }

  final halves = r.halvesBeforeStop(clock) ?? clock.edges.length;
  final gaps = [
    for (var p = 0; p < halves; p++)
      if (r.addedTime[p] == null) clock.periodName(p).toLowerCase(),
  ];
  if (gaps.isNotEmpty) {
    todo('Added time is missing: ${gaps.join(', ')}');
  } else if (halves > 0) {
    good(
      'Added time: '
      '${[for (var p = 0; p < halves; p++) '+${r.addedTime[p]}'].join(' and ')}',
    );
  }

  String subs(String id) {
    final concussion = r.concussionSub(id) != null;
    return '${short(id)} ${r.subsUsed(id)} of ${r.subsAllowed(id, subsBase)}'
        '${concussion ? ' and 1 concussion substitute' : ''}';
  }

  good('Substitutions: ${subs(r.homeId)}, ${subs(r.awayId)}');

  if (fixture.isCupMatch) {
    if (r.needsAfterNinety(cup: true, clock: clock)) {
      todo('The score is level: was there extra time, or penalties?');
    } else if (r.goesToPenalties(cup: true, clock: clock)) {
      final s = r.shootout;
      final h = s.score(home: true), a = s.score(home: false);
      s.isOver
          ? good(
              '${team(s.homeWon! ? r.homeId : r.awayId)} won '
              '${h > a ? '$h–$a' : '$a–$h'} on penalties',
            )
          : todo("The penalties aren't finished");
    }
  }

  final last = end.times[ReportTime.finalWhistle];
  // Those that are set, in the order they should happen
  final times = [for (final t in ReportTime.values) ?end.times[t]];
  if (last == null) {
    todo('The time of the final whistle is missing', here: true);
  } else if ([
    for (var i = 1; i < times.length; i++) times[i - 1].isBefore(times[i]),
  ].contains(false)) {
    todo('The times are not in order', here: true);
  } else {
    good('Final whistle at ${formatTime(last)}');
  }

  if (end.ownIncident != null && end.ownIncident!.trim().isEmpty) {
    todo('Type the incident, or untick it', here: true);
  }
  return out;
}

/// The reasons to pick from for each ending ("Type your own" ends every
/// list).
List<String> endingReasons(MatchEnding e, {required int minPlayers}) =>
    switch (e) {
      MatchEnding.fullTime => const [],
      MatchEnding.abandoned => ReportReasons.abandoned(minPlayers),
      MatchEnding.noShow => ReportReasons.noShow,
      MatchEnding.walkover => ReportReasons.walkover,
    };
