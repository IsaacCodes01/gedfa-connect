import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

// What the FA's Home says about matches (HT6): which ones have a problem,
// the next matchdays by date, and where each match of today stands. No
// Flutter here, so it is easy to test (test/fa_home_test.dart).

/// A saved team sheet: (match ID, team ID).
typedef SheetKey = (String, String);

enum ProblemKind {
  noReferee,

  /// Nobody but the referee to keep the live log (4d8): only a warning (gold), the match can be
  /// played (only the referee is required; Isaac, 11 Nov 2026).
  noBench,
  cantMakeIt,
  noSheet,
  lockedNoSheet,
  reportLate,
}

/// One thing the FA should do something about in a match.
class MatchProblem {
  const MatchProblem(
    this.kind,
    this.fixture, {
    this.team,
    this.place,
    this.person,
  });

  final ProblemKind kind;
  final Fixture fixture;

  /// The club without a sheet.
  final FixtureSide? team;

  /// The official who can't come, or whose report is late.
  final OfficialPlace? place;
  final AppointedOfficial? person;

  bool get isMinor => kind == ProblemKind.noBench;

  String text(DateTime now) => switch (kind) {
    ProblemKind.noReferee => 'No referee yet',
    ProblemKind.noBench => 'No 4th official or commissioner',
    ProblemKind.cantMakeIt => "${person!.name} can't make it (${place!.label})",
    ProblemKind.noSheet =>
      '${team!.name} has no team sheet. It locks in '
          '${shortTime(fixture.sheetDueAt!.difference(now))}',
    ProblemKind.lockedNoSheet => 'Locked. ${team!.name} saved no sheet',
    ProblemKind.reportLate =>
      'The report was due ${_dueWords(ReportDuty(fixture, referee: person!).dueAt, now)}',
  };

  static String _dueWords(DateTime due, DateTime now) => daysTo(due, now) == 0
      ? 'at ${formatTime(due)}'
      : '${formatShortDate(due)}, ${formatTime(due)}';
}

/// "28 min", "2 h", "2 h 40 min"
String shortTime(Duration d) {
  final minutes = d.inMinutes < 1 ? 1 : d.inMinutes;
  final h = minutes ~/ 60, m = minutes % 60;
  return [if (h > 0) '$h h', if (m > 0) '$m min'].join(' ');
}

/// What is wrong with a match's officials.
List<MatchProblem> officialsProblems(Fixture f, MatchOfficials? officials) => [
  if (officials == null || !officials.hasReferee)
    MatchProblem(ProblemKind.noReferee, f)
  else if (liveLogPlace(officials) == OfficialPlace.referee)
    MatchProblem(ProblemKind.noBench, f),
  for (final MapEntry(key: place, value: who)
      in (officials?.places ?? const {}).entries)
    if (officials!.cantMake.containsKey(who.uid))
      MatchProblem(ProblemKind.cantMakeIt, f, place: place, person: who),
];

// ---------- Next matches ----------

/// One competition's matches on one date.
class NextGroup {
  const NextGroup({
    required this.matches,
    required this.problems,
    required this.sheets,
  });

  final List<Fixture> matches;
  final List<MatchProblem> problems;

  /// Team sheets saved, of two for each match; null = not known.
  final int? sheets;

  Fixture get first => matches.first;

  /// Matches (not lines) with a problem.
  int get bad => {for (final p in problems) p.fixture.id}.length;
  int get officialsReady => matches.length - bad;

  /// "Division", "Juvenile U15", "Division Cup"
  String get name => competitionName(first);

  /// "Division · Matchday 8 · 5 matches"
  String get title => [
    name,
    if (first.ageGroup == null && !first.isCupMatch) 'Matchday ${first.round}',
    matchCount(matches.length),
  ].join(' · ');

  /// "3:30 pm", "1:00 and 3:00 pm", "from 10:00 am"
  String get times => kickoffTimes(matches);
}

class NextDay {
  const NextDay(this.date, this.groups);

  final DateTime date;
  final List<NextGroup> groups;

  int get bad => groups.fold(0, (sum, g) => sum + g.bad);
  int get matches => groups.fold(0, (sum, g) => sum + g.matches.length);

  /// "3 matches · all have a referee"
  String get line {
    final without = {
      for (final g in groups)
        for (final p in g.problems)
          if (p.kind == ProblemKind.noReferee) p.fixture.id,
    }.length;
    return '${matchCount(matches)} · '
        '${without == 0
            ? matches == 1
                  ? 'has a referee'
                  : 'all have a referee'
            : '$without without a referee'}';
  }
}

String matchCount(int n) => n == 1 ? '1 match' : '$n matches';

String competitionName(Fixture f) =>
    [f.category.label, if (f.isCupMatch) 'Cup', ?f.ageGroup?.label].join(' ');

String kickoffTimes(List<Fixture> matches) {
  final times = {
    for (final f in [
      ...matches,
    ]..sort((a, b) => a.kickoffAt!.compareTo(b.kickoffAt!)))
      formatTime(f.kickoffAt!),
  }.toList();
  if (times.length == 1) return times.single;
  if (times.length > 2) return 'from ${times.first}';
  final [a, b] = times;
  // "1:00 and 3:00 pm"
  return a.split(' ').last == b.split(' ').last
      ? '${a.split(' ').first} and $b'
      : '$a and $b';
}

typedef _Key = (String, String?);
_Key _keyOf(Fixture f) => (f.competitionId, f.ageGroup?.label);

/// Each competition's next matchday from tomorrow on, one entry per real
/// date, the soonest first. A single match moved to midweek doesn't hide
/// the full matchday after it: matchdays are taken until one has at least
/// half of the competition's usual matches.
List<Fixture> nextMatchdayMatches(List<Fixture> all, DateTime now) {
  final coming = [
    for (final f in all)
      if (f.isScheduled && f.kickoffAt != null && daysTo(f.kickoffAt!, now) > 0)
        f,
  ]..sort((a, b) => a.kickoffAt!.compareTo(b.kickoffAt!));

  final usual = <_Key, int>{};
  final sizes = <(_Key, int), int>{};
  for (final f in all) {
    if (f.isCancelled) continue;
    final n = sizes.update(
      (_keyOf(f), f.round),
      (n) => n + 1,
      ifAbsent: () => 1,
    );
    if (n > (usual[_keyOf(f)] ?? 0)) usual[_keyOf(f)] = n;
  }

  final taken = <_Key, Set<int>>{};
  final full = <_Key>{};
  for (final f in coming) {
    final key = _keyOf(f);
    if (full.contains(key)) continue;
    if (!(taken[key] ??= {}).add(f.round)) continue;
    final here = coming
        .where((g) => _keyOf(g) == key && g.round == f.round)
        .length;
    if (here * 2 >= usual[key]!) full.add(key);
  }
  return [
    for (final f in coming)
      if (taken[_keyOf(f)]!.contains(f.round)) f,
  ];
}

/// [matches] (from [nextMatchdayMatches]) by date, then by competition.
/// [sheets] null = the saved sheets couldn't be read.
List<NextDay> nextDays(
  List<Fixture> matches,
  Map<String, MatchOfficials> officials,
  Set<SheetKey>? sheets,
) {
  final days = <DateTime, Map<_Key, List<Fixture>>>{};
  for (final f in matches) {
    final k = f.kickoffAt!.toLocal();
    ((days[DateTime(k.year, k.month, k.day)] ??= {})[_keyOf(f)] ??= []).add(f);
  }
  return [
    for (final MapEntry(key: date, value: groups) in days.entries)
      NextDay(date, [
        for (final list in groups.values)
          NextGroup(
            matches: list,
            problems: [
              for (final f in list) ...officialsProblems(f, officials[f.id]),
            ],
            sheets: sheets == null
                ? null
                : [
                    for (final f in list)
                      for (final s in [f.home, f.away])
                        if (sheets.contains((f.id, s.id))) s,
                  ].length,
          ),
      ]),
  ];
}

// ---------- Match day ----------

/// Where a match of the day stands, in the order of the list.
enum DayStage {
  needsYou,
  playing,
  ready,

  /// The referee's report waits for the FA.
  reportSent,

  /// Played, or sent back to the referee: the report is still to come.
  waiting,
  done,
}

class DayMatch {
  const DayMatch(
    this.fixture,
    this.stage, {
    this.problems = const [],
    this.officials,
    this.duty,
    this.isLocked = false,
  });

  final Fixture fixture;
  final DayStage stage;
  final List<MatchProblem> problems;
  final MatchOfficials? officials;

  /// Played: the report the referee still has to send.
  final ReportDuty? duty;
  final bool isLocked;

  /// [sheets] null = couldn't be read: nothing is said about them.
  /// [toReview] null = not known yet.
  factory DayMatch.of(
    Fixture f,
    MatchOfficials? officials,
    Set<SheetKey>? sheets,
    Set<String>? toReview,
    DateTime now,
  ) {
    final result = f.result;
    if (result != null) {
      return DayMatch(
        f,
        result.isApproved
            ? DayStage.done
            : toReview == null || toReview.contains(f.id)
            ? DayStage.reportSent
            : DayStage.waiting,
        officials: officials,
      );
    }
    if (f.isPlayed(now)) {
      final duty = ReportDuty.of([f], {f.id: ?officials}, now).firstOrNull;
      final late_ = duty != null && duty.isLate(now);
      return DayMatch(
        f,
        late_ ? DayStage.needsYou : DayStage.waiting,
        problems: [
          if (late_)
            MatchProblem(
              ProblemKind.reportLate,
              f,
              place: OfficialPlace.referee,
              person: duty.person,
            ),
        ],
        officials: officials,
        duty: duty,
      );
    }
    if (!now.isBefore(f.kickoffAt!)) {
      return DayMatch(f, DayStage.playing, officials: officials);
    }
    final locked = !now.isBefore(f.sheetDueAt!);
    final problems = [
      ...officialsProblems(f, officials),
      if (sheets != null)
        for (final side in [f.home, f.away])
          if (!sheets.contains((f.id, side.id)))
            MatchProblem(
              locked ? ProblemKind.lockedNoSheet : ProblemKind.noSheet,
              f,
              team: side,
            ),
    ];
    return DayMatch(
      f,
      problems.isEmpty ? DayStage.ready : DayStage.needsYou,
      problems: problems,
      officials: officials,
      isLocked: locked,
    );
  }
}

/// The matches of the day [daysAgo] days back (0 = today), the ones with a
/// problem on top, then by where they stand and by kick-off.
List<DayMatch> dayMatches(
  List<Fixture> all,
  Map<String, MatchOfficials> officials,
  Set<SheetKey>? sheets,
  Set<String>? toReview,
  DateTime now, {
  int daysAgo = 0,
}) =>
    [
      for (final f in all)
        if (f.isScheduled &&
            f.kickoffAt != null &&
            daysTo(f.kickoffAt!, now) == -daysAgo)
          DayMatch.of(f, officials[f.id], sheets, toReview, now),
    ]..sort((a, b) {
      final s = a.stage.index.compareTo(b.stage.index);
      return s != 0 ? s : a.fixture.kickoffAt!.compareTo(b.fixture.kickoffAt!);
    });

/// The three numbers in the match day header: what needs the FA, then the
/// two that say the most right now.
List<(int, String)> dayNumbers(List<DayMatch> day) {
  int of(DayStage s) => day.where((m) => m.stage == s).length;
  final readyAt = {
    for (final m in day)
      if (m.stage == DayStage.ready) formatTime(m.fixture.kickoffAt!),
  };
  final need = of(DayStage.needsYou), sent = of(DayStage.reportSent);
  final rest = [
    (of(DayStage.playing), 'playing'),
    (
      of(DayStage.ready),
      readyAt.length == 1
          ? 'ready for ${readyAt.single.split(' ').first}'
          : 'ready',
    ),
    (sent, sent == 1 ? 'report sent' : 'reports sent'),
    (of(DayStage.waiting), 'to report'),
    (of(DayStage.done), 'approved'),
  ];
  final some = [
    ...rest.where((r) => r.$1 > 0),
    ...rest.where((r) => r.$1 == 0),
  ].take(2);
  return [(need, need == 1 ? 'needs you now' : 'need you now'), ...some];
}

/// "MATCH DAY · DIVISION · MATCHDAY 8", "MATCH DAY · DIVISION AND JUVENILE"
String matchDayLabel(List<DayMatch> day) {
  final matches = [for (final m in day) m.fixture];
  final categories = {for (final f in matches) f.category};
  if (categories.length > 1) return 'MATCH DAY · DIVISION AND JUVENILE';
  final names = {for (final f in matches) competitionName(f)};
  final rounds = {for (final f in matches) f.round};
  return [
    'MATCH DAY',
    names.length == 1
        ? names.single.toUpperCase()
        : categories.single.label.toUpperCase(),
    if (names.length == 1 && rounds.length == 1 && !matches.first.isCupMatch)
      'MATCHDAY ${rounds.single}',
  ].join(' · ');
}

/// Today's pages: Division and Juvenile when both play, the age groups
/// inside Juvenile when more than one plays.
Map<Competition, List<DayMatch>> byCompetition(List<DayMatch> day) => {
  for (final c in Competition.values)
    if (day.any((m) => m.fixture.category == c))
      c: [
        for (final m in day)
          if (m.fixture.category == c) m,
      ],
};

Map<String, List<DayMatch>> byAgeGroup(List<DayMatch> day) {
  final groups = <String, List<DayMatch>>{};
  for (final m in day) {
    (groups[m.fixture.ageGroup?.label ?? ''] ??= []).add(m);
  }
  return {for (final k in groups.keys.toList()..sort()) k: groups[k]!};
}

/// "in 4 days", "tomorrow"
String inDays(DateTime date, DateTime now) => switch (daysTo(date, now)) {
  <= 0 => 'today',
  1 => 'tomorrow',
  final n => 'in $n days',
};

/// "sent today", "sent Sunday", "sent Sat 2 Jan"
String sentWhen(DateTime? sent, DateTime now) {
  if (sent == null) return 'just sent';
  return switch (-daysTo(sent, now)) {
    <= 0 => 'sent today',
    1 => 'sent yesterday',
    < 7 => 'sent ${formatLongDate(sent).split(',').first}',
    _ => 'sent ${formatShortDate(sent)}',
  };
}

/// "Oldest has waited 3 days"
String waitedLine(DateTime? since, DateTime now) {
  final days = since == null ? 0 : -daysTo(since, now);
  return days < 1
      ? 'Sent today'
      : 'Oldest has waited $days ${days == 1 ? 'day' : 'days'}';
}

/// "2 come back this Saturday": the first day somebody may play again.
/// [returns]: each suspended player's match to come back for, when known.
String comeBackLine(Iterable<DateTime?> returns, DateTime now) {
  if (returns.isEmpty) return 'Nobody is suspended';
  final dates = returns.nonNulls.toList()..sort();
  if (dates.isEmpty) return 'Their return match has no date yet';
  final first = dates.first;
  final n = dates.where((d) => daysTo(d, first) == 0).length;
  final when = switch (daysTo(first, now)) {
    <= 0 => 'today',
    1 => 'tomorrow',
    < 7 => 'this ${formatLongDate(first).split(',').first}',
    _ => 'on ${formatShortDate(first)}',
  };
  return '$n ${n == 1 ? 'comes' : 'come'} back $when';
}

/// "POT", "POT and AFR", "POT, AFR and 3 more"
String someNames(List<String> names) => names.length > 3
    ? '${names.take(2).join(', ')} and ${names.length - 2} more'
    : names.length < 2
    ? names.join()
    : '${names.take(names.length - 1).join(', ')} and ${names.last}';

// ---------- Remind ----------

/// The Remind button (Isaac): it rests for 10 minutes after each reminder,
/// so a club isn't flooded. The rules check the same.
const reminderRest = Duration(minutes: 10);

bool isResting(DateTime? last, DateTime now) =>
    last != null && now.difference(last) < reminderRest;

/// The small line under Call and Remind. [byApp]: when the app itself told
/// the referee that the report is late.
String reminderLine(DateTime? last, DateTime now, {DateTime? byApp}) {
  if (last == null) {
    return byApp == null
        ? 'No reminder sent yet'
        : daysTo(byApp, now) == 0
        ? 'Reminded by the app at ${formatTime(byApp)}'
        : 'Reminded by the app on ${formatShortDate(byApp)}, '
              '${formatTime(byApp)}';
  }
  if (!isResting(last, now)) return 'Reminded at ${formatTime(last)}';
  final ago = now.difference(last).inMinutes;
  return 'Last reminder: ${formatTime(last)}, '
      '${ago < 1 ? 'just now' : '$ago min ago'}. '
      'Again from ${formatTime(last.add(reminderRest))}';
}
