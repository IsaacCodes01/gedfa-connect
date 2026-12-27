import 'package:gedfa_connect/features/fixtures/domain/cup.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_calendar.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_reasons.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';

/// The first row of filters on Season stats (HT7).
enum StatSide {
  division('Division', null),
  u13('U13', AgeGroup.u13),
  u15('U15', AgeGroup.u15),
  u17('U17', AgeGroup.u17);

  const StatSide(this.label, this.group);

  final String label;
  final AgeGroup? group;

  /// "Division", "Juvenile U15"
  String get fullLabel => group == null ? label : 'Juvenile $label';

  /// On a picture to share, for people outside the app: "Division 3"
  String get publicLabel => group == null ? 'Division 3' : fullLabel;
}

/// The second row: every match, or only one kind.
enum StatComp {
  all('All', null),
  league('League', MatchKind.league),
  cup('Cup', MatchKind.cup),
  gala('Gala', MatchKind.gala);

  const StatComp(this.label, this.kind);

  final String label;
  final MatchKind? kind;

  /// Alone, without the list around it: "All competitions", "Cup".
  String get fullLabel => kind == null ? 'All competitions' : label;
}

/// What the dropdown offers.
enum StatCategory {
  overview('Overview', ''),
  goals('Goals', 'goals'),
  assists('Assists', 'assists'),
  cards('All cards', 'cards'),
  yellow('Yellow cards', 'yellow cards'),
  red('Red cards', 'red cards'),
  cleanSheets('Clean sheets', 'clean sheets'),
  penalties('Penalties', 'penalties'),
  ownGoals('Own goals', 'own goals'),
  headers('Headers', 'headers'),
  freeKicks('Free kicks', 'free kicks');

  const StatCategory(this.label, this.unit);

  final String label;

  /// "105 goals"
  final String unit;

  /// "goal" for 1, "goals" for more.
  String unitFor(int n) => n != 1
      ? unit
      : this == penalties
      ? 'penalty'
      : unit.replaceFirst(RegExp(r's$'), '');
}

/// One line of a ranking: a player, or a team ([playerId] null).
class StatRow {
  StatRow._(this.team, {this.playerId, this.playerName});

  final FixtureSide team;
  final String? playerId;
  final String? playerName;

  /// 1, 2, 2, 4: the same number shares a place.
  int place = 0;
  int count = 0;

  /// Cards only: a second yellow counts as a red.
  int yellow = 0;
  int red = 0;

  /// Penalties only.
  int missed = 0;

  String get name => playerName ?? team.name;
  String get id => playerId ?? team.id;
}

/// The numbers of one side and kind of match, for the Season stats page
/// (HT7). Only from reports the FA approved, except the counts of matches
/// still to come. Nothing here is saved: it is worked out from the reports.
class SeasonStats {
  SeasonStats._(this.fixtures, this._reports, this._sides, this._now);

  factory SeasonStats.of({
    required Iterable<Fixture> fixtures,
    required Iterable<MatchReport> approved,
    required DateTime now,
    Map<String, Cup> cups = const {},
    StatSide side = StatSide.division,
    StatComp comp = StatComp.all,
  }) {
    final chosen = [
      for (final f in fixtures)
        if (f.ageGroup == side.group &&
            (comp.kind == null || MatchKind.of(f, cups) == comp.kind))
          f,
    ];
    final byId = {for (final f in chosen) f.id: f};
    return SeasonStats._(
      chosen,
      [
        for (final r in approved)
          if (byId[r.fixtureId] case final f?) (f, r),
      ],
      {
        for (final f in chosen)
          for (final s in [f.home, f.away]) s.id: s,
      },
      now,
    );
  }

  /// Only the matches that pass [test] (one matchday, only the league).
  SeasonStats only(bool Function(Fixture) test) => SeasonStats._(
    [
      for (final f in fixtures)
        if (test(f)) f,
    ],
    [
      for (final m in _reports)
        if (test(m.$1)) m,
    ],
    _sides,
    _now,
  );

  /// The matchdays with an approved report, the newest first.
  List<MatchdayChoice> get matchdays {
    final rounds = {for (final (f, _) in _reports) f.round};
    return [
      for (final m in MatchdayChoice.of(fixtures, _now).reversed)
        if (rounds.contains(m.round)) m,
    ];
  }

  /// Still to be played, by time; a postponed match with no new date last.
  late final List<Fixture> coming =
      [
        for (final f in fixtures)
          if (f.isPostponed ||
              f.isScheduled && (f.kickoffAt?.isAfter(_now) ?? false))
            f,
      ]..sort((a, b) {
        final x = a.kickoffAt, y = b.kickoffAt;
        if (x == null || y == null) {
          return x == y ? 0 : (x == null ? 1 : -1);
        }
        return x.compareTo(y);
      });

  /// The matchdays with a match that has a date to come, the next one
  /// first.
  List<MatchdayChoice> get comingMatchdays {
    final rounds = {
      for (final f in coming)
        if (f.isScheduled) f.round,
    };
    return [
      for (final m in MatchdayChoice.of(coming, _now))
        if (rounds.contains(m.round)) m,
    ];
  }

  /// Every match of the season that fits the filters.
  final List<Fixture> fixtures;
  final List<(Fixture, MatchReport)> _reports;
  final Map<String, FixtureSide> _sides;
  final DateTime _now;

  /// No approved report yet.
  bool get isEmpty => _reports.isEmpty;

  // ---------- Matches ----------

  /// It kicked off: not a team that didn't turn up or refused to start.
  static bool _kickedOff(MatchReport r) => r.end.kickedOff;

  late final List<(Fixture, MatchReport)> _played = [
    for (final m in _reports)
      if (_kickedOff(m.$2)) m,
  ];

  /// Played to the end: the only ones for clean sheets and records.
  late final List<(Fixture, MatchScore)> _finished = [
    for (final (f, r) in _played)
      if (r.end.finished) (f, _scoreOf(r)),
  ];

  static MatchScore _scoreOf(MatchReport r) {
    final (home, away) = r.score();
    return (home: home, away: away);
  }

  int get played => _played.length;

  /// Played, or decided by the FA without being played: wins and draws add
  /// up to this one.
  late final int settled = _reports
      .where((m) => _kickedOff(m.$2) || m.$1.result?.counted != null)
      .length;

  /// A cancelled match will never be played, so it isn't planned.
  late final int planned = fixtures.where((f) => !f.isCancelled).length;
  late final int stillToPlay = fixtures
      .where((f) => !f.isCancelled && f.result == null && !f.isPlayed(_now))
      .length;

  /// Kicked off, but the report isn't here or not approved yet.
  int get waitingForReport => fixtures
      .where((f) => !f.isCancelled && !(f.result?.isApproved ?? false))
      .where((f) => f.result != null || f.isPlayed(_now))
      .length;

  late final int postponed = fixtures.where((f) => f.isPostponed).length;
  late final int cancelled = fixtures.where((f) => f.isCancelled).length;
  late final int awarded = fixtures
      .where((f) => f.result?.awarded != null)
      .length;

  // ---------- Goals ----------

  late final int homeGoals = _played.fold(0, (n, m) => n + m.$2.score().$1);
  late final int awayGoals = _played.fold(0, (n, m) => n + m.$2.score().$2);
  int get goals => homeGoals + awayGoals;

  /// "My team" (Season Stats 2, D): one team's own numbers; null before its
  /// first approved report. They are the numbers of the rankings.
  TeamSeason? teamSeason(String teamId) {
    final side = _sides[teamId];
    final mine = _reports
        .where((m) => m.$1.home.id == teamId || m.$1.away.id == teamId)
        .toList();
    if (side == null || mine.isEmpty) return null;

    /// [s] as this team sees it: (its goals, the other side's).
    (int, int) own(Fixture f, MatchScore s) =>
        f.home.id == teamId ? (s.home, s.away) : (s.away, s.home);
    var won = 0, drawn = 0, lost = 0, conceded = 0, played = 0;
    for (final (f, r) in mine) {
      final counted = f.result?.counted;
      if (_kickedOff(r) || counted != null) played++;
      if (_kickedOff(r)) conceded += own(f, _scoreOf(r)).$2;
      if (counted == null) continue;
      final (us, them) = own(f, counted);
      us > them
          ? won++
          : us < them
          ? lost++
          : drawn++;
    }
    StatRow? team(StatCategory c) =>
        ranking(c, teams: true).where((r) => r.team.id == teamId).firstOrNull;
    return TeamSeason._(
      side: side,
      played: played,
      won: won,
      drawn: drawn,
      lost: lost,
      conceded: conceded,
      missedPenalties: team(StatCategory.penalties)?.missed ?? 0,
      totals: {for (final c in StatCategory.values) c: team(c)?.count ?? 0},
      everyone: _playersOf(teamId),
    );
  }

  List<TeamPlayer> _playersOf(String teamId) {
    final players = <String, TeamPlayer>{};
    for (final c in StatCategory.values) {
      for (final r in ranking(c)) {
        if (r.team.id != teamId) continue;
        final p = players[r.playerId!] ??= TeamPlayer._(r.playerId!, r.name);
        p._numbers[c] = r.count;
        if (c == StatCategory.penalties) p.missed = r.missed;
      }
    }
    return players.values.toList();
  }

  int goalsOf(GoalKind kind) =>
      _events.where((e) => e.$2.isGoal && e.$2.goal == kind).length;

  /// Goals of one half, by the length of this match's halves (U13 play 25
  /// minutes). Extra time belongs to neither.
  int goalsInHalf(int half) => _played.fold(0, (n, m) {
    final clock = MatchClock.of(m.$1, extraTime: true);
    return n +
        m.$2.events
            .where((e) => e.isGoal && clock.periodOf(e.minute) == half - 1)
            .length;
  });

  int get missedPenalties => _events.where((e) => e.$2.isMiss).length;

  // ---------- Results ----------

  /// The result that counts, as in the league table: the FA's when it
  /// awarded one, else the one on the pitch.
  late final List<MatchScore> _results = [
    for (final (f, _) in _reports) ?f.result?.counted,
  ];

  int get results => _results.length;
  int get homeWins => _results.where((s) => s.home > s.away).length;
  int get draws => _results.where((s) => s.home == s.away).length;
  int get awayWins => _results.where((s) => s.home < s.away).length;

  /// As played on the pitch; null before the first win / goal.
  (Fixture, MatchScore)? get biggestWin => _most(
    (s) => (s.home - s.away).abs() * 100 + s.home + s.away,
    where: (s) => s.home != s.away,
  );
  (Fixture, MatchScore)? get mostGoals =>
      _most((s) => s.home + s.away, where: (s) => s.home + s.away > 0);

  (Fixture, MatchScore)? _most(
    int Function(MatchScore) value, {
    required bool Function(MatchScore) where,
  }) {
    (Fixture, MatchScore)? best;
    for (final m in _finished) {
      if (!where(m.$2)) continue;
      if (best == null || value(m.$2) > value(best.$2)) best = m;
    }
    return best;
  }

  // ---------- Cards ----------

  late final List<(MatchReport, MatchEvent)> _events = [
    for (final (_, r) in _played)
      for (final e in r.events) (r, e),
  ];

  late final List<(MatchReport, MatchEvent, bool)> _cards = [
    for (final (r, e) in _events)
      if (e.isCard) (r, e, r.isSecondYellow(e)),
  ];

  int get cards => _cards.length;
  int get secondYellows => _cards.where((c) => c.$3).length;
  int get straightReds =>
      _cards.where((c) => c.$2.card == CardColour.red).length;
  int get yellows => cards - secondYellows - straightReds;

  /// The most common first. A reason typed by hand is "Other".
  late final List<(String, int)> reasons = () {
    final counts = <String, int>{};
    for (final (_, e, second) in _cards) {
      final reason = second
          ? ReportReasons.secondYellow
          : ReportReasons.known.contains(e.reason)
          ? e.reason!
          : ReportReasons.other;
      counts.update(reason, (n) => n + 1, ifAbsent: () => 1);
    }
    return [for (final e in counts.entries) (e.key, e.value)]..sort(
      (a, b) => a.$2 != b.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1),
    );
  }();

  // ---------- Rankings ----------

  final _rankings = <(StatCategory, bool), List<StatRow>>{};

  /// Everybody from the most down to 1.
  List<StatRow> ranking(StatCategory category, {bool teams = false}) =>
      _rankings[(category, teams)] ??= _rank(category, teams);

  /// Every team, then every player, with all their numbers together: what
  /// the search on Overview finds.
  late final List<StatSum> everybody = _everybody();

  List<StatSum> _everybody() {
    final sums = <String, StatSum>{};
    for (final teams in const [true, false]) {
      for (final c in StatSum.counted) {
        for (final r in ranking(c, teams: teams)) {
          final sum = sums[r.playerId ?? r.team.id] ??= StatSum._(r);
          sum.numbers[c] = r.count;
          if (c == StatCategory.penalties) sum.missed = r.missed;
        }
      }
    }
    return sums.values.toList()..sort((a, b) {
      final team = a.row.playerId == null;
      if (team != (b.row.playerId == null)) return team ? -1 : 1;
      return _byName(a.row.name, a.row.id, b.row.name, b.row.id);
    });
  }

  /// Of the whole filter: every one belongs to a team.
  int total(StatCategory category) =>
      ranking(category, teams: true).fold(0, (n, r) => n + r.count);

  List<StatRow> _rank(StatCategory category, bool teams) {
    final rows = <String, StatRow>{};

    /// The line of a team, or of its player; null for a coach (a team
    /// official has no player ID, only a place on that match's sheet).
    StatRow? row(MatchReport r, String teamId, String? playerId) {
      final side = _sides[teamId];
      if (side == null) return null;
      if (teams) return rows[teamId] ??= StatRow._(side);
      if (playerId == null || r.squad(teamId).official(playerId) != null) {
        return null;
      }
      return rows[playerId] ??= StatRow._(
        side,
        playerId: playerId,
        playerName: r.squad(teamId).player(playerId)?.name ?? 'Unknown',
      );
    }

    switch (category) {
      case StatCategory.overview:
        return const [];
      case StatCategory.cleanSheets:
        for (final (f, r) in _played) {
          if (!r.end.finished) continue;
          final s = _scoreOf(r);
          if (s.away == 0) row(r, f.home.id, _keeperOf(r, f.home.id))?.count++;
          if (s.home == 0) row(r, f.away.id, _keeperOf(r, f.away.id))?.count++;
        }
      case StatCategory.cards || StatCategory.yellow || StatCategory.red:
        for (final (r, e, second) in _cards) {
          final red = second || e.card == CardColour.red;
          if (category == StatCategory.yellow && red) continue;
          if (category == StatCategory.red && !red) continue;
          final line = row(r, e.teamId, e.playerId);
          if (line == null) continue;
          line.count++;
          red ? line.red++ : line.yellow++;
        }
      default:
        for (final (r, e) in _events) {
          if (e.isMiss && category == StatCategory.penalties) {
            row(r, e.teamId, e.playerId)?.missed++;
          }
          if (!e.isGoal) continue;
          final own = e.goal == GoalKind.own;
          final line = switch (category) {
            // An own goal is a goal for the other team, for no player
            StatCategory.goals when own =>
              teams ? row(r, r.scoringTeam(e), null) : null,
            StatCategory.goals => row(r, e.teamId, e.playerId),
            StatCategory.assists when e.assistId != null => row(
              r,
              e.teamId,
              e.assistId,
            ),
            StatCategory.penalties when e.goal == GoalKind.penalty => row(
              r,
              e.teamId,
              e.playerId,
            ),
            StatCategory.headers when e.goal == GoalKind.header => row(
              r,
              e.teamId,
              e.playerId,
            ),
            StatCategory.freeKicks when e.goal == GoalKind.freeKick => row(
              r,
              e.teamId,
              e.playerId,
            ),
            StatCategory.ownGoals when own => row(r, e.teamId, e.playerId),
            _ => null,
          };
          line?.count++;
        }
    }

    final list = [
      for (final r in rows.values)
        if (r.count > 0 || r.missed > 0) r,
    ];
    list.sort((a, b) {
      if (a.count != b.count) return b.count.compareTo(a.count);
      if (a.red != b.red) return b.red.compareTo(a.red);
      return _byName(a.name, a.id, b.name, b.id);
    });
    return _placed(list);
  }

  /// 1, 2, 2, 4
  static List<StatRow> _placed(List<StatRow> list) {
    for (final (i, r) in list.indexed) {
      r.place = i > 0 && list[i - 1].count == r.count
          ? list[i - 1].place
          : i + 1;
    }
    return list;
  }

  /// Only the players of one team, with the places inside the team. The
  /// lines are copies: the league's own places stay as they are.
  List<StatRow> rankingInside(String teamId, StatCategory category) => _placed([
    for (final r in ranking(category))
      if (r.team.id == teamId)
        StatRow._(r.team, playerId: r.playerId, playerName: r.playerName)
          ..count = r.count
          ..yellow = r.yellow
          ..red = r.red
          ..missed = r.missed,
  ]);

  /// The goalkeeper on the team sheet, if nobody replaced them (Isaac, 26
  /// Dec 2026); otherwise the clean sheet is only the team's.
  static String? _keeperOf(MatchReport r, String teamId) {
    final keeper = r
        .squad(teamId)
        .starters
        .where((p) => p.goalkeeper)
        .firstOrNull;
    return keeper != null && r.stateOf(teamId, keeper.id).onPitch
        ? keeper.id
        : null;
  }
}

/// A to Z. Two people with the same name: by their ID, so the order is the
/// same on every phone.
int _byName(String a, String aId, String b, String bId) {
  final names = a.toLowerCase().compareTo(b.toLowerCase());
  return names != 0 ? names : aId.compareTo(bId);
}

/// One team's season: the numbers above "My team", and its players.
class TeamSeason {
  const TeamSeason._({
    required this.side,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.conceded,
    required this.missedPenalties,
    required this.totals,
    required this.everyone,
  });

  final FixtureSide side;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int conceded;
  final int missedPenalties;
  final Map<StatCategory, int> totals;

  /// In no order; see [players].
  final List<TeamPlayer> everyone;

  int total(StatCategory c) => totals[c] ?? 0;

  String get record => '$played played · $won won · $drawn drawn · $lost lost';

  /// "2 of 3" when one was missed.
  String get penalties {
    final scored = total(StatCategory.penalties);
    return missedPenalties == 0
        ? '$scored'
        : '$scored of ${scored + missedPenalties}';
  }

  /// Everybody with a number, the most of [by] first.
  List<TeamPlayer> players([StatCategory by = StatCategory.goals]) =>
      [...everyone]..sort((a, b) {
        for (final c in [by, StatCategory.goals, StatCategory.assists]) {
          if (a.count(c) != b.count(c)) return b.count(c) - a.count(c);
        }
        return _byName(a.name, a.id, b.name, b.id);
      });
}

/// A player on "My team".
class TeamPlayer {
  TeamPlayer._(this.id, this.name);

  final String id;
  final String name;
  final _numbers = <StatCategory, int>{};
  int missed = 0;

  int count(StatCategory c) => _numbers[c] ?? 0;

  /// The five columns; the rest is in [others].
  static const columns = [
    StatCategory.goals,
    StatCategory.assists,
    StatCategory.cleanSheets,
    StatCategory.yellow,
    StatCategory.red,
  ];

  /// "1 penalty · 1 free kick"
  String get others => [
    for (final (n, one, more) in [
      (count(StatCategory.headers), 'header', 'headers'),
      (count(StatCategory.penalties), 'penalty', 'penalties'),
      (missed, 'penalty missed', 'penalties missed'),
      (count(StatCategory.freeKicks), 'free kick', 'free kicks'),
      (count(StatCategory.ownGoals), 'own goal', 'own goals'),
    ])
      if (n > 0) '$n ${n == 1 ? one : more}',
  ].join(' · ');
}

/// One player or team with every number they have (Season Stats 2).
class StatSum {
  StatSum._(this.row);

  /// Who: only the names of this line count, not its number.
  final StatRow row;
  final numbers = <StatCategory, int>{};
  int missed = 0;

  /// All cards, headers and free kicks are in the others already.
  static const counted = [
    StatCategory.goals,
    StatCategory.assists,
    StatCategory.cleanSheets,
    StatCategory.yellow,
    StatCategory.red,
    StatCategory.ownGoals,
    StatCategory.penalties,
  ];
}

/// The lines whose player or team has [query] in the name; everyone keeps
/// their place.
List<StatRow> searchRows(List<StatRow> rows, String query) => [
  for (final r in rows)
    if (_named(r, query)) r,
];

List<StatSum> searchSums(List<StatSum> sums, String query) => [
  for (final s in sums)
    if (_named(s.row, query)) s,
];

bool _named(StatRow r, String query) =>
    '${r.playerName ?? ''} ${r.team.name} ${r.team.shortName}'
        .toLowerCase()
        .contains(query.trim().toLowerCase());
