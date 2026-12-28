import 'dart:convert';

import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';

/// [miss] = a penalty that wasn't scored (HT5). It is its own type, not a
/// kind of goal, so nothing can ever count it in the score: an app from
/// before HT5 leaves it out.
enum MatchEventType { goal, card, sub, miss }

/// How a goal was scored (header and free kick since HT5; the names are
/// what Firestore stores). Goals from before HT5 count as open play.
enum GoalKind {
  open('Open play'),
  header('Header'),
  freeKick('Free kick'),
  penalty('Penalty'),
  own('Own goal');

  const GoalKind(this.label);
  final String label;

  /// Isaac, 26 Dec 2026: not for a free kick, a penalty or an own goal.
  bool get canHaveAssist => this == open || this == header;
}

enum CardColour { yellow, red }

T? _enum<T extends Enum>(List<T> values, Object? name) =>
    values.where((v) => v.name == name).firstOrNull;

/// One thing that happened in a match (4a1): a goal, a card, a
/// substitution or a missed penalty (HT5), always with its minute.
///
/// [teamId] and [playerId] are the person's own team and ID; an own goal
/// counts for the other side ([MatchReport.scoringTeam]). In a
/// substitution [playerId] goes off and [onId] comes on.
class MatchEvent {
  const MatchEvent({
    required this.id,
    required this.type,
    required this.teamId,
    required this.playerId,
    required this.minute,
    this.added = 0,
    this.goal = GoalKind.open,
    this.assistId,
    this.card = CardColour.yellow,
    this.onId,
    this.reason,
    this.serious = false,
  });

  /// Counts up inside one report; the order of two events in one minute.
  final int id;
  final MatchEventType type;
  final String teamId;
  final String playerId;
  final int minute;
  final int added;
  final GoalKind goal;

  /// Only for a goal from open play or a header.
  final String? assistId;
  final CardColour card;
  final String? onId;

  /// Picked from a list or typed. Required for a card in the report.
  final String? reason;

  /// A serious injury, noted for the FA only.
  final bool serious;

  bool get isGoal => type == MatchEventType.goal;
  bool get isCard => type == MatchEventType.card;
  bool get isSub => type == MatchEventType.sub;
  bool get isMiss => type == MatchEventType.miss;
  bool get isHeadInjury => isSub && reason == ReportReasons.headInjury;

  /// The player going off was hurt: its own icon (Isaac, 25 Dec 2026).
  bool get isInjury =>
      isSub && (serious || reason == ReportReasons.injury || isHeadInjury);
  bool get canHaveAssist => isGoal && goal.canHaveAssist;

  int get at => minute * 100 + added;
  String get minuteText => MatchClock.text(minute, added);

  /// The small word on a timeline: "Header", "Penalty missed"; null for a
  /// goal from open play, a card or a substitution.
  String? get kindText => isMiss
      ? 'Penalty missed'
      : isGoal && goal != GoalKind.open
      ? goal.label
      : null;

  MatchEvent withAssist(String? id) => MatchEvent(
    id: this.id,
    type: type,
    teamId: teamId,
    playerId: playerId,
    minute: minute,
    added: added,
    goal: goal,
    assistId: id,
    reason: reason,
  );

  MatchEvent withId(int id) => MatchEvent(
    id: id,
    type: type,
    teamId: teamId,
    playerId: playerId,
    minute: minute,
    added: added,
    goal: goal,
    assistId: assistId,
    card: card,
    onId: onId,
    reason: reason,
    serious: serious,
  );

  /// Put back from the FA's notes (4b).
  MatchEvent asSerious() => MatchEvent.fromMap({...toMap(), 'serious': true})!;

  /// Everything about it in one line: two events with the same
  /// fingerprint are the same event, word for word (4a2).
  String get fingerprint => jsonEncode(toMap());

  Map<String, dynamic> toMap() => {
    'id': id,
    'type': type.name,
    'teamId': teamId,
    'playerId': playerId,
    'minute': minute,
    if (added > 0) 'added': added,
    if (isGoal) 'goal': goal.name,
    'assistId': ?assistId,
    if (isCard) 'card': card.name,
    'onId': ?onId,
    'reason': ?reason,
    if (serious) 'serious': true,
  };

  static MatchEvent? fromMap(Object? m) {
    if (m is! Map) return null;
    final type = _enum(MatchEventType.values, m['type']);
    final id = m['id'], team = m['teamId'], player = m['playerId'];
    final minute = m['minute'];
    if (type == null ||
        id is! int ||
        team is! String ||
        player is! String ||
        minute is! int) {
      return null;
    }
    return MatchEvent(
      id: id,
      type: type,
      teamId: team,
      playerId: player,
      minute: minute,
      added: m['added'] as int? ?? 0,
      goal: _enum(GoalKind.values, m['goal']) ?? GoalKind.open,
      assistId: m['assistId'] as String?,
      card: _enum(CardColour.values, m['card']) ?? CardColour.yellow,
      onId: m['onId'] as String?,
      reason: m['reason'] as String?,
      serious: m['serious'] == true,
    );
  }
}

/// A player of the match, copied from the team sheet: shirt number for
/// this match, name, and whether they started.
class ReportPlayer {
  const ReportPlayer({
    required this.id,
    required this.name,
    required this.number,
    required this.starter,
    this.goalkeeper = false,
  });

  final String id;
  final String name;
  final int number;
  final bool starter;
  final bool goalkeeper;

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'number': number,
    'starter': starter,
    if (goalkeeper) 'goalkeeper': true,
  };

  static ReportPlayer? fromMap(Object? m) {
    if (m is! Map) return null;
    final id = m['id'];
    if (id is! String) return null;
    return ReportPlayer(
      id: id,
      name: m['name'] as String? ?? '',
      number: m['number'] as int? ?? 0,
      starter: m['starter'] == true,
      goalkeeper: m['goalkeeper'] == true,
    );
  }
}

/// A coach or manager who can be carded: [id] is their place on the sheet.
class ReportOfficial {
  const ReportOfficial({
    required this.id,
    required this.name,
    required this.role,
  });

  final String id;
  final String name;
  final String role;

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'role': role};

  static ReportOfficial? fromMap(Object? m) {
    if (m is! Map || m['id'] is! String) return null;
    return ReportOfficial(
      id: m['id'] as String,
      name: m['name'] as String? ?? '',
      role: m['role'] as String? ?? '',
    );
  }
}

/// Who a team had on its sheet. Kept inside the draft too, so the names
/// are there when the phone has no signal.
class ReportSquad {
  const ReportSquad({this.players = const [], this.officials = const []});

  factory ReportSquad.fromSheet(TeamSheet s) {
    ReportPlayer player(String id, bool starter) => ReportPlayer(
      id: id,
      name: s.players[id]?.name ?? 'Player',
      number: s.numbers[id] ?? s.players[id]?.usual ?? 0,
      starter: starter,
      goalkeeper: s.goalkeeperId == id,
    );
    List<ReportPlayer> sorted(List<String> ids, bool starter) =>
        [for (final id in ids) player(id, starter)]
          ..sort((a, b) => a.number.compareTo(b.number));
    return ReportSquad(
      players: [...sorted(s.starters, true), ...sorted(s.bench, false)],
      officials: [
        for (final (i, o) in s.officials.indexed)
          ReportOfficial(id: 'official-$i', name: o.name, role: o.roleText),
      ],
    );
  }

  final List<ReportPlayer> players;
  final List<ReportOfficial> officials;

  bool get isEmpty => players.isEmpty;
  List<ReportPlayer> get starters => [
    for (final p in players)
      if (p.starter) p,
  ];
  List<ReportPlayer> get bench => [
    for (final p in players)
      if (!p.starter) p,
  ];

  ReportPlayer? player(String? id) =>
      players.where((p) => p.id == id).firstOrNull;
  ReportOfficial? official(String? id) =>
      officials.where((o) => o.id == id).firstOrNull;

  Map<String, dynamic> toMap() => {
    'players': [for (final p in players) p.toMap()],
    'officials': [for (final o in officials) o.toMap()],
  };

  static ReportSquad fromMap(Object? m) => m is! Map
      ? const ReportSquad()
      : ReportSquad(
          players: [
            for (final p in m['players'] as List? ?? const [])
              ?ReportPlayer.fromMap(p),
          ],
          officials: [
            for (final o in m['officials'] as List? ?? const [])
              ?ReportOfficial.fromMap(o),
          ],
        );
}

/// Where one person stands in the match, worked out from the events
/// (never saved a second time).
class PersonState {
  bool onPitch = false;
  MatchEvent? wentOff;
  MatchEvent? cameOn;
  MatchEvent? sentOff;
  int yellows = 0;
  int goals = 0;

  bool get played => onPitch || wentOff != null || sentOff != null;
}

/// The referee's report of one match (4a1): the events, the added time of
/// each half and who was on both sheets. The score, who is on the pitch,
/// second yellows and the substitutions used all come from [events].
class MatchReport {
  const MatchReport({
    required this.fixtureId,
    required this.homeId,
    required this.awayId,
    this.events = const [],
    this.addedTime = const {},
    this.squads = const {},
    this.savedAt,
    this.live = false,
    this.fromLog = const {},
    this.end = const ReportEnd(),
    this.signedAt,
    this.signedBy,
  });

  final String fixtureId;
  final String homeId;
  final String awayId;
  final List<MatchEvent> events;

  /// Period (0 = first half) → minutes added. Missing = not recorded yet.
  final Map<int, int> addedTime;

  /// Team ID → its sheet.
  final Map<String, ReportSquad> squads;

  /// When the draft was last saved on this device; null = nothing written.
  final DateTime? savedAt;

  /// This is the live log (4a2), not the report: a card's reason may wait.
  final bool live;

  /// What the referee took from the live log: the entry's ID → its
  /// fingerprint then. So nothing comes twice, a removed one stays away,
  /// and a later correction in the log is noticed. An event taken keeps
  /// the log's ID.
  final Map<int, String> fromLog;

  /// How it ended, penalties, times, incidents and notes (4a3).
  final ReportEnd end;

  /// Signed and on its way to GEDFA, or there (4b): locked.
  final DateTime? signedAt;
  final String? signedBy;

  /// The draft with the referee's signature.
  MatchReport signed(DateTime at, String by) => MatchReport.fromMap({
    ...toMap(),
    'signedAt': at.toIso8601String(),
    'signedBy': by,
  })!;

  MatchReport withoutSignature() => MatchReport.fromMap(
    toMap()
      ..remove('signedAt')
      ..remove('signedBy'),
  )!;

  String otherTeam(String teamId) => teamId == homeId ? awayId : homeId;
  ReportSquad squad(String teamId) => squads[teamId] ?? const ReportSquad();

  MatchReport copyWith({
    List<MatchEvent>? events,
    Map<int, int>? addedTime,
    Map<String, ReportSquad>? squads,
    DateTime? savedAt,
    Map<int, String>? fromLog,
    ReportEnd? end,
  }) => MatchReport(
    fixtureId: fixtureId,
    homeId: homeId,
    awayId: awayId,
    events: events ?? this.events,
    addedTime: addedTime ?? this.addedTime,
    squads: squads ?? this.squads,
    savedAt: savedAt ?? this.savedAt,
    live: live,
    fromLog: fromLog ?? this.fromLog,
    end: end ?? this.end,
    signedAt: signedAt,
    signedBy: signedBy,
  );

  int get nextId => events.fold(0, (m, e) => e.id > m ? e.id : m) + 1;

  /// Adds [e], or replaces the event with its ID.
  MatchReport withEvent(MatchEvent e) => copyWith(
    events: [
      for (final o in events)
        if (o.id != e.id) o,
      e,
    ],
  );

  MatchReport withoutEvent(int id) => copyWith(
    events: [
      for (final o in events)
        if (o.id != id) o,
    ],
  );

  /// In the order they happened.
  List<MatchEvent> get timeline => [...events]..sort(_order);

  static int _order(MatchEvent a, MatchEvent b) =>
      a.at != b.at ? a.at.compareTo(b.at) : a.id.compareTo(b.id);

  /// The team a goal counts for.
  String scoringTeam(MatchEvent e) =>
      e.goal == GoalKind.own ? otherTeam(e.teamId) : e.teamId;

  /// The side of the timeline an event sits on.
  bool isHomeSide(MatchEvent e) =>
      (e.isGoal ? scoringTeam(e) : e.teamId) == homeId;

  /// (home, away) at the end of [minute] with its added time; the final
  /// score without one.
  (int, int) score({int? upTo}) {
    var home = 0, away = 0;
    for (final e in events) {
      if (!e.isGoal || (upTo != null && e.minute > upTo)) continue;
      scoringTeam(e) == homeId ? home++ : away++;
    }
    return (home, away);
  }

  /// How [personId] stands after every event up to [until] (`MatchEvent.at`;
  /// [inclusive] or just before it), leaving out the event [without].
  PersonState stateOf(
    String teamId,
    String personId, {
    int? until,
    bool inclusive = true,
    int? without,
  }) {
    final s = PersonState()
      ..onPitch = squad(teamId).player(personId)?.starter ?? false;
    for (final e in timeline) {
      if (e.teamId != teamId || e.id == without) continue;
      if (until != null && (inclusive ? e.at > until : e.at >= until)) break;
      switch (e.type) {
        case MatchEventType.miss:
          break;
        case MatchEventType.goal:
          if (e.playerId == personId && e.goal != GoalKind.own) s.goals++;
        case MatchEventType.sub:
          if (e.playerId == personId) {
            s
              ..onPitch = false
              ..wentOff = e;
          } else if (e.onId == personId) {
            s
              ..onPitch = true
              ..cameOn = e;
          }
        case MatchEventType.card:
          if (e.playerId != personId) continue;
          if (e.card == CardColour.yellow) s.yellows++;
          if (e.card == CardColour.red || s.yellows == 2) {
            s
              ..onPitch = false
              ..sentOff ??= e;
          }
      }
    }
    return s;
  }

  /// A yellow for someone who already had one: shown as yellow-red. Worked
  /// out, so it corrects itself when the first yellow is removed.
  bool isSecondYellow(MatchEvent e) =>
      e.isCard &&
      e.card == CardColour.yellow &&
      timeline
          .takeWhile((o) => o.id != e.id)
          .any(
            (o) =>
                o.isCard &&
                o.card == CardColour.yellow &&
                o.teamId == e.teamId &&
                o.playerId == e.playerId,
          );

  bool needsReason(MatchEvent e) =>
      !live &&
      e.isCard &&
      (e.reason ?? '').trim().isEmpty &&
      !isSecondYellow(e);

  int get reasonsMissing => events.where(needsReason).length;

  /// The team's one concussion substitute (IFAB, additional permanent
  /// concussion substitutions): its first head injury on the timeline. A
  /// later head injury is a normal substitution.
  MatchEvent? concussionSub(String teamId) =>
      timeline.where((e) => e.teamId == teamId && e.isHeadInjury).firstOrNull;

  /// The substitutions of a team that count: all but the concussion
  /// substitute.
  List<MatchEvent> _countedSubs(String teamId) {
    final concussion = concussionSub(teamId)?.id;
    return [
      for (final e in timeline)
        if (e.isSub && e.teamId == teamId && e.id != concussion) e,
    ];
  }

  int subsUsed(String teamId) => _countedSubs(teamId).length;

  /// [base] (League settings), plus one when the other team used its
  /// concussion substitute. Never more than one.
  int subsAllowed(String teamId, int base) =>
      base + (concussionSub(otherTeam(teamId)) == null ? 0 : 1);

  /// "11 Y. Sarpong", or the coach's name: how people are written.
  String personText(
    String teamId,
    String? id, {
    String Function(String)? name,
  }) {
    final n = name ?? (String s) => s;
    final p = squad(teamId).player(id);
    if (p != null) return '${p.number} ${n(p.name)}';
    final o = squad(teamId).official(id);
    return o == null ? 'Unknown' : n(o.name);
  }

  /// Why [e] can't be right next to the other events, or null. Checked
  /// when it is entered ([entering]) and again for every event on the
  /// timeline, because correcting one event may break a later one.
  String? problemOf(
    MatchEvent e, {
    required MatchClock clock,
    required int subsBase,
    bool entering = false,
  }) {
    final minute = clock.problem(e.minute, e.added);
    if (minute != null) return minute;

    PersonState state(String id, {bool inclusive = true}) =>
        stateOf(e.teamId, id, until: e.at, inclusive: inclusive, without: e.id);
    bool onPitch(String id) =>
        state(id, inclusive: false).onPitch || state(id).onPitch;
    String who(String id) => personText(e.teamId, id);

    if (e.isCard) {
      final sent = state(e.playerId, inclusive: false).sentOff;
      return sent == null
          ? null
          : '${who(e.playerId)} was already sent off at ${sent.minuteText}';
    }
    if (!onPitch(e.playerId)) {
      return '${who(e.playerId)} was not on the pitch at ${e.minuteText}';
    }
    final assist = e.assistId;
    if (assist != null && !onPitch(assist)) {
      return '${who(assist)} (assist) was not on the pitch at ${e.minuteText}';
    }
    if (!e.isSub) return null;

    final on = e.onId;
    if (on == null) return 'Choose who comes on';
    final onState = stateOf(e.teamId, on, without: e.id);
    if (squad(e.teamId).player(on)?.starter ?? false) {
      return '${who(on)} started the match';
    }
    if (onState.cameOn != null) return '${who(on)} came on already';
    if (state(on, inclusive: false).sentOff != null) {
      return '${who(on)} was sent off';
    }
    final allowed = subsAllowed(e.teamId, subsBase);
    final after = withEvent(e);
    final bool tooMany;
    if (entering) {
      // Only when this one adds to the count: the concussion substitute
      // is still allowed when the others are used up
      final used = after.subsUsed(e.teamId);
      tooMany = used > allowed && used > withoutEvent(e.id).subsUsed(e.teamId);
    } else {
      tooMany =
          after._countedSubs(e.teamId).indexWhere((o) => o.id == e.id) >=
          allowed;
    }
    if (!tooMany) return null;
    return after.concussionSub(e.teamId) == null
        ? 'All $allowed substitutions are used. '
              'Only a head injury is still allowed'
        : 'All $allowed substitutions and the concussion substitute are '
              'used. The team plays on with one player fewer';
  }

  Map<String, dynamic> toMap() => {
    'v': 1,
    'fixtureId': fixtureId,
    'homeId': homeId,
    'awayId': awayId,
    'events': [for (final e in timeline) e.toMap()],
    'addedTime': {for (final e in addedTime.entries) '${e.key}': e.value},
    'squads': {for (final e in squads.entries) e.key: e.value.toMap()},
    'savedAt': ?savedAt?.toIso8601String(),
    'end': end.toMap(),
    'signedAt': ?signedAt?.toIso8601String(),
    'signedBy': ?signedBy,
    if (fromLog.isNotEmpty)
      'fromLog': {for (final e in fromLog.entries) '${e.key}': e.value},
  };

  static MatchReport? fromMap(Object? m) {
    if (m is! Map) return null;
    final fixture = m['fixtureId'], home = m['homeId'], away = m['awayId'];
    if (fixture is! String || home is! String || away is! String) return null;
    return MatchReport(
      fixtureId: fixture,
      homeId: home,
      awayId: away,
      events: [
        for (final e in m['events'] as List? ?? const [])
          ?MatchEvent.fromMap(e),
      ],
      addedTime: {
        for (final e in (m['addedTime'] as Map? ?? const {}).entries)
          if (int.tryParse('${e.key}') case final period? when e.value is int)
            period: e.value as int,
      },
      squads: {
        for (final e in (m['squads'] as Map? ?? const {}).entries)
          '${e.key}': ReportSquad.fromMap(e.value),
      },
      savedAt: DateTime.tryParse('${m['savedAt']}'),
      end: ReportEnd.fromMap(m['end']),
      signedAt: DateTime.tryParse('${m['signedAt']}'),
      signedBy: m['signedBy'] as String?,
      fromLog: {
        for (final e in (m['fromLog'] as Map? ?? const {}).entries)
          ?int.tryParse('${e.key}'): '${e.value}',
      },
    );
  }
}
