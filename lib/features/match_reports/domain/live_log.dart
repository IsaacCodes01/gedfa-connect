import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// Where the match stands in the live log.
enum LiveStage {
  first,
  halfTime,
  second,
  finished;

  /// How many halves are over.
  int get periodsOver => switch (this) {
    first => 0,
    halfTime || second => 1,
    finished => 2,
  };
}

/// Who keeps the live log (Isaac, 24 Dec 2026): the 4th official, or the
/// commissioner when none is appointed, or when the commissioner said the
/// 4th official isn't here (25 Dec 2026). With neither of them the referee
/// keeps it, after each half or at full time (4d8). The rules check the same.
OfficialPlace? liveLogPlace(MatchOfficials? officials) {
  if (officials == null) return null;
  for (final p in const [
    OfficialPlace.fourth,
    OfficialPlace.commissioner,
    OfficialPlace.referee,
  ]) {
    if (p == OfficialPlace.fourth && officials.isFourthAbsent) continue;
    if (officials[p] != null) return p;
  }
  return null;
}

bool isLiveLogger(MatchOfficials? officials, String? uid) {
  final place = liveLogPlace(officials);
  return uid != null && place != null && officials![place]!.uid == uid;
}

/// `liveLogs/{fixtureId}` (4a2): what the 4th official wrote from the
/// bench while the match was played. The referee's report is filled from
/// it; the report is the official one.
class LiveLog {
  const LiveLog({
    this.events = const {},
    this.addedTime = const {},
    this.stage = LiveStage.first,
    this.secondHalfAt,
    this.byName = '',
    this.place = OfficialPlace.fourth,
  });

  /// The key of the half's added time and stage; an event's key is its ID.
  static const periodKey = 'period';

  final Map<int, MatchEvent> events;
  final Map<int, int> addedTime;
  final LiveStage stage;

  /// When "Start the second half" was pressed: the minute counts from it.
  final DateTime? secondHalfAt;

  /// Who wrote last, and their place in the match.
  final String byName;
  final OfficialPlace place;

  bool get isEmpty =>
      events.isEmpty && addedTime.isEmpty && stage == LiveStage.first;
  bool get isFinished => stage == LiveStage.finished;

  /// "N. Boateng, 4th official"
  String get byLine => '${shortName(byName)}, ${place.label}';

  LiveLog copyWith({
    Map<int, MatchEvent>? events,
    Map<int, int>? addedTime,
    LiveStage? stage,
    DateTime? secondHalfAt,
    String? byName,
    OfficialPlace? place,
  }) => LiveLog(
    events: events ?? this.events,
    addedTime: addedTime ?? this.addedTime,
    stage: stage ?? this.stage,
    secondHalfAt: secondHalfAt ?? this.secondHalfAt,
    byName: byName ?? this.byName,
    place: place ?? this.place,
  );

  /// What GEDFA has ([server]), with this phone's entries that are still
  /// on their way ([pending] keys) on top. Entries nobody is waiting for
  /// always come from the server, so two phones never undo each other.
  static LiveLog merge(LiveLog? server, LiveLog mine, Set<String> pending) {
    if (server == null) return mine;
    final events = {...server.events};
    for (final key in pending) {
      final id = int.tryParse(key);
      if (id == null) continue;
      final e = mine.events[id];
      e == null ? events.remove(id) : events[id] = e;
    }
    final period = pending.contains(periodKey) ? mine : server;
    return LiveLog(
      events: events,
      addedTime: period.addedTime,
      stage: period.stage,
      secondHalfAt: period.secondHalfAt,
      byName: pending.isEmpty ? server.byName : mine.byName,
      place: pending.isEmpty ? server.place : mine.place,
    );
  }

  /// The minute being played, to start the minute box on: only a guess
  /// (a match may kick off late), so it is easy to correct. Null in the
  /// breaks.
  int? minuteAt(Fixture f, MatchClock clock, DateTime now) {
    final from = switch (stage) {
      LiveStage.first => f.kickoffAt,
      LiveStage.second => secondHalfAt,
      _ => null,
    };
    if (from == null) return null;
    final played = now.difference(from).inMinutes + 1;
    return stage == LiveStage.first
        ? played.clamp(1, clock.half)
        : (clock.half + played).clamp(clock.half + 1, clock.half * 2);
  }

  /// "Second half · 67'"
  String lineAt(Fixture f, MatchClock clock, DateTime now) {
    final minute = minuteAt(f, clock, now);
    return switch (stage) {
      LiveStage.first => "First half · $minute'",
      LiveStage.halfTime => 'Half-time',
      LiveStage.second =>
        minute == null ? 'Second half' : "Second half · $minute'",
      LiveStage.finished => 'Full time',
    };
  }

  /// The log drawn like a report: the same timeline and the same checks.
  MatchReport toReport(Fixture f, Map<String, ReportSquad> squads) =>
      MatchReport(
        fixtureId: f.id,
        homeId: f.home.id,
        awayId: f.away.id,
        events: [...events.values],
        addedTime: addedTime,
        squads: squads,
        live: true,
      );

  /// The referee's report as it starts: already filled.
  MatchReport startReport(Fixture f) => MatchReport(
    fixtureId: f.id,
    homeId: f.home.id,
    awayId: f.away.id,
    events: [...events.values],
    addedTime: addedTime,
    fromLog: {for (final e in events.values) e.id: e.fingerprint},
  );

  Map<String, dynamic> toMap() => {
    'events': {for (final e in events.values) '${e.id}': e.toMap()},
    'addedTime': {for (final e in addedTime.entries) '${e.key}': e.value},
    'stage': stage.name,
    'secondHalfAt': ?secondHalfAt?.toIso8601String(),
    'byName': byName,
    'place': place.name,
  };

  /// [secondHalfAt] is a date (from GEDFA) or its text (this phone's copy).
  static LiveLog fromMap(Map<dynamic, dynamic> m) => LiveLog(
    events: {
      for (final e
          in (m['events'] as Map? ?? const {}).values
              .map(MatchEvent.fromMap)
              .nonNulls)
        e.id: e,
    },
    addedTime: {
      for (final e in (m['addedTime'] as Map? ?? const {}).entries)
        if (int.tryParse('${e.key}') case final period? when e.value is int)
          period: e.value as int,
    },
    stage:
        LiveStage.values.where((s) => s.name == m['stage']).firstOrNull ??
        LiveStage.first,
    secondHalfAt: switch (m['secondHalfAt']) {
      final DateTime d => d,
      final String s => DateTime.tryParse(s),
      _ => null,
    },
    byName: m['byName'] as String? ?? '',
    place:
        OfficialPlace.fromString(m['place'] as String?) ?? OfficialPlace.fourth,
  );
}

/// One line of "New from the live log".
class LogNews {
  const LogNews(this.event, {this.mine, this.changed = false});

  /// As it stands in the live log.
  final MatchEvent event;

  /// What the referee has already that looks like it.
  final MatchEvent? mine;

  /// The referee took this entry before; the log was corrected since.
  final bool changed;

  /// Nothing like it in the report: Add all takes it.
  bool get isFresh => mine == null;
}

/// Two entries this close, for the same person, are probably the same.
const _sameWithin = 3;

/// What the live log has and [report] doesn't, in the order it happened.
/// It only looks: the referee adds, and nothing they wrote is ever
/// overwritten by itself (Isaac, 24 Dec 2026).
List<LogNews> newsFromLog(MatchReport report, LiveLog log) {
  final news = <LogNews>[];
  final entries = [...log.events.values]
    ..sort((a, b) => a.at != b.at ? a.at - b.at : a.id.compareTo(b.id));
  for (final e in entries) {
    final taken = report.fromLog[e.id];
    if (taken == e.fingerprint) continue;
    if (taken != null) {
      final mine = report.events.where((o) => o.id == e.id).firstOrNull;
      // Removed by the referee, or already corrected the same way
      if (mine == null || mine.fingerprint == e.fingerprint) continue;
      news.add(LogNews(e, mine: mine, changed: true));
      continue;
    }
    news.add(
      LogNews(
        e,
        mine: report.events
            .where(
              (o) =>
                  !report.fromLog.containsKey(o.id) &&
                  o.type == e.type &&
                  o.teamId == e.teamId &&
                  o.playerId == e.playerId &&
                  (o.minute - e.minute).abs() <= _sameWithin,
            )
            .firstOrNull,
      ),
    );
  }
  return news;
}

extension TakeFromLog on MatchReport {
  /// The referee's tap on Add, Use or Add all.
  MatchReport take(Iterable<MatchEvent> entries) {
    var report = this;
    for (final e in entries) {
      report = report.withEvent(e);
    }
    return report.copyWith(
      fromLog: {...fromLog, for (final e in entries) e.id: e.fingerprint},
    );
  }

  /// The referee's tap on Skip: the entry isn't wanted, so it leaves the
  /// box. The report stays as it is.
  MatchReport skip(MatchEvent entry) =>
      copyWith(fromLog: {...fromLog, entry.id: entry.fingerprint});

  /// Added time the referee hasn't written is filled in from the log.
  MatchReport withLogTimes(LiveLog? log) => log == null
      ? this
      : copyWith(addedTime: {...log.addedTime, ...addedTime});
}
