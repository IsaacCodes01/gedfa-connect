import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/suspensions/domain/player_suspension.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

/// What the team's Home shows (TDa, mockup td-team-dashboard), worked out
/// from lists the team app already reads. No Flutter here, so it is easy
/// to test (test/team_home_test.dart).

/// The Division | Juvenile switch on Fixtures (TDc; Home has pills since
/// HT4). It only picks which MATCHES show. [ageGroup] null = all age groups.
class MatchView {
  const MatchView({this.competition, this.ageGroup});

  /// Null = not chosen yet: the club's first competition.
  final Competition? competition;
  final AgeGroup? ageGroup;

  /// The competition really shown for a club playing in [categories]
  /// (a choice the club doesn't play falls back to its first one).
  Competition shownFor(Set<Competition> categories) =>
      competition != null && categories.contains(competition)
      ? competition!
      : Competition.values.firstWhere(
          categories.contains,
          orElse: () => Competition.division,
        );

  /// The same view for a club playing in [groups] (HT3): an age group kept
  /// on the phone that the club has left shows all of them again.
  MatchView within(List<AgeGroup> groups) =>
      ageGroup == null || groups.contains(ageGroup)
      ? this
      : MatchView(competition: competition);

  /// The matches of [all] that this view shows.
  List<Fixture> filter(List<Fixture> all, Set<Competition> categories) {
    final shown = shownFor(categories);
    return [
      for (final f in all)
        if (f.category == shown &&
            (shown == Competition.division ||
                ageGroup == null ||
                f.ageGroup == ageGroup))
          f,
    ];
  }
}

/// A side of the club: the Division, or one juvenile age group (HT4).
typedef TeamSide = BanCompetition;

/// The sides of a club, the Division first.
List<TeamSide> sidesOf(Set<Competition> categories, List<AgeGroup> groups) => [
  if (categories.contains(Competition.division)) const TeamSide.division(),
  if (categories.contains(Competition.juvenile))
    for (final g in groups) TeamSide.juvenile(g),
];

TeamSide sideOf(Fixture f) => f.ageGroup == null
    ? const TeamSide.division()
    : TeamSide.juvenile(f.ageGroup!);

DateTime _day(DateTime d) {
  final l = d.toLocal();
  return DateTime(l.year, l.month, l.day);
}

/// Whole calendar days from [now] to [d] (0 = today).
int daysTo(DateTime d, DateTime now) =>
    (_day(d).difference(_day(now)).inHours / 24).round();

List<Fixture> _byKickoff(Iterable<Fixture> all) =>
    all.toList()..sort((a, b) => a.kickoffAt!.compareTo(b.kickoffAt!));

/// Every match still to play, soonest first.
List<Fixture> matchesToCome(List<Fixture> all, DateTime now) => _byKickoff([
  for (final f in all)
    if (f.isScheduled && f.kickoffAt != null && !f.isPlayed(now)) f,
]);

/// One page for each side with a match to come: its next one, the soonest
/// first, whatever day of the week it is.
List<Fixture> nextOfEachSide(List<Fixture> all, DateTime now) {
  final seen = <TeamSide>{};
  return [
    for (final f in matchesToCome(all, now))
      if (seen.add(sideOf(f))) f,
  ];
}

/// Match day: today's matches by kick-off, the played ones last. They stay
/// until midnight, so the score is seen here too.
List<Fixture> matchesToday(List<Fixture> all, DateTime now) {
  final today = _byKickoff([
    for (final f in all)
      if (f.isScheduled &&
          f.kickoffAt != null &&
          daysTo(f.kickoffAt!, now) == 0)
        f,
  ]);
  return [
    for (final f in today)
      if (!f.isPlayed(now)) f,
    for (final f in today)
      if (f.isPlayed(now)) f,
  ];
}

/// What the header counts down to on match day: the first team sheet that
/// locks, then the first kick-off; null once every match has started.
({Fixture match, bool toLock})? countdownOf(List<Fixture> today, DateTime now) {
  for (final f in today) {
    if (now.isBefore(f.sheetDueAt!)) return (match: f, toLock: true);
  }
  for (final f in today) {
    if (now.isBefore(f.kickoffAt!)) return (match: f, toLock: false);
  }
  return null;
}

/// The last [count] results, newest first: matches whose score counts (from
/// the moment the referee sends the report). [side] null = all of them.
List<Fixture> lastResults(List<Fixture> all, {TeamSide? side, int count = 5}) =>
    _byKickoff([
      for (final f in all)
        if (f.isScheduled &&
            f.kickoffAt != null &&
            f.result?.counted != null &&
            (side == null || side.covers(f)))
          f,
    ]).reversed.take(count).toList();

/// When a sheet is due: "2:00 pm" today, "tomorrow, 2:30 pm", "Sat, 2:00
/// pm" this week, "Wed 6 Jan, 2:30 pm" later.
String dueWords(DateTime due, DateTime now) {
  final time = formatTime(due);
  return switch (daysTo(due, now)) {
    <= 0 => time,
    1 => 'tomorrow, $time',
    < 7 => '${formatShortDate(due).substring(0, 3)}, $time',
    _ => '${formatShortDate(due)}, $time',
  };
}

/// "Can play on Saturday", "Can play today", "Can play on Sat 9 Jan".
String canPlayLabel(DateTime? kickoff, DateTime now) {
  if (kickoff == null) return 'Can play';
  return switch (daysTo(kickoff, now)) {
    <= 0 => 'Can play today',
    1 => 'Can play tomorrow',
    < 7 => 'Can play on ${formatLongDate(kickoff).split(',').first}',
    _ => 'Can play on ${formatShortDate(kickoff)}',
  };
}

/// An approved player who can't be picked now: suspended by the FA, or
/// marked injured or unavailable by the club in Profiles.
class PlayerOut {
  const PlayerOut(this.player, {this.ban, this.availability});

  final Player player;
  final BanStatus? ban;
  final Availability? availability;

  bool get isSuspended => ban != null;

  /// "suspended", "injured", "unavailable"
  String get word =>
      isSuspended ? 'suspended' : availability!.label.toLowerCase();

  /// "Suspended: red card, 1 match left", "Marked injured in Profiles"
  String get reason => isSuspended
      ? 'Suspended: ${ban!.suspension.reasonLabel.toLowerCase()}, '
            '${ban!.leftText}'
      : 'Marked $word in Profiles';

  static PlayerOut? of(
    Player p,
    Map<String, BanStatus> bans,
    Map<String, PlayerProfile> profiles,
  ) {
    if (!p.isApproved) return null;
    final ban = bans[p.id];
    if (ban != null) return PlayerOut(p, ban: ban);
    final a = profiles[p.id]?.availability ?? Availability.available;
    return a == Availability.available ? null : PlayerOut(p, availability: a);
  }
}

/// One side's approved players: who can play, and who can't (the suspended
/// first).
class SideSquad {
  const SideSquad({required this.approved, required this.out});

  factory SideSquad.of(
    TeamSide side,
    List<Player> players,
    Map<String, BanStatus> bans,
    Map<String, PlayerProfile> profiles,
  ) {
    final squad = [
      for (final p in players)
        if (p.isApproved &&
            p.category == side.category &&
            (side.ageGroup == null || p.ageGroup == side.ageGroup))
          p,
    ];
    final out = [for (final p in squad) ?PlayerOut.of(p, bans, profiles)];
    return SideSquad(
      approved: squad.length,
      out: [
        ...out.where((o) => o.isSuspended),
        ...out.where((o) => !o.isSuspended),
      ],
    );
  }

  final int approved;
  final List<PlayerOut> out;

  int get canPlay => approved - out.length;
}

/// The blue chip on the Next match card: "Today", "Tomorrow", "in 4 days",
/// counted in calendar days (a Saturday match seen on Tuesday night is
/// "in 4 days"), and "On now" after kick-off.
String countdownLabel(DateTime kickoff, DateTime now) {
  final k = kickoff.toLocal();
  final n = now.toLocal();
  if (!k.isAfter(n)) return 'On now';
  final days = DateTime(
    k.year,
    k.month,
    k.day,
  ).difference(DateTime(n.year, n.month, n.day)).inDays;
  return switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => 'in $days days',
  };
}

/// How ready one squad is for a match (Isaac, 10 Nov 2026): a full
/// matchday squad is `matchdaySquad` (18) approved players; with fewer but
/// at least `minPlayers` (7) the team can still play.
class SquadReadiness {
  const SquadReadiness({
    required this.approved,
    required this.full,
    required this.minimum,
  });

  final int approved;
  final int full;
  final int minimum;

  bool get isFull => approved >= full;
  bool get canPlay => approved >= minimum;

  /// Players still to add for a full squad.
  int get missing => isFull ? 0 : full - approved;

  /// Players still to add before the team can play at all.
  int get missingToPlay => canPlay ? 0 : minimum - approved;
}

/// The kinds of row in the team's "Needs you" (only what the TEAM must
/// do; what waits for the FA is TDb's "Waiting on the FA").
enum TeamNeedKind {
  playersSentBack,
  correctionAsked,
  screening,
  feeOwed,
  squadShort,
}

/// One "Needs you" row's facts; the screen turns them into words.
class TeamNeed {
  const TeamNeed({
    required this.kind,
    this.count = 0,
    this.players = const [],
    this.competition,
    this.ageGroup,
    this.readiness,
    this.urgent = false,
  });

  final TeamNeedKind kind;

  /// Players sent back, children waiting for screening.
  final int count;

  /// The players sent back.
  final List<Player> players;

  /// Squad short: which squad.
  final Competition? competition;
  final AgeGroup? ageGroup;
  final SquadReadiness? readiness;

  /// Red: the team can't play yet, or nothing of the fee is paid.
  final bool urgent;
}

/// Everything the team must do now, in the order of the mockup (TD1):
/// players sent back, a correction the FA asked for, children waiting for
/// a screening day, the fee, then squads short of a full matchday squad
/// (the Division, then each juvenile age group the club plays).
List<TeamNeed> teamNeeds({
  required Set<Competition> categories,
  required List<Player> players,
  required List<AgeGroup> juvenileGroups,
  required bool correctionAsked,
  required bool screeningPlanned,
  required int feeLeft,
  required bool feeStarted,
  required int matchdaySquad,
  required int minPlayers,
}) {
  // Sent back by the FA to fix (a juvenile "needs correcting" too); a
  // child found not eligible can't be fixed, so it isn't a to-do
  final sentBack = [
    for (final p in players)
      if (p.status == ApprovalStatus.rejected && !p.notEligible) p,
  ];
  final waitingScreening = players.where((p) => p.isWaitingForScreening);

  SquadReadiness readiness(Iterable<Player> squad) => SquadReadiness(
    approved: squad.where((p) => p.isApproved).length,
    full: matchdaySquad,
    minimum: minPlayers,
  );

  // Null-aware elements: a full squad adds no row
  final squads = <TeamNeed>[
    if (categories.contains(Competition.division))
      ?_squadNeed(
        readiness(players.where((p) => p.category == Competition.division)),
        Competition.division,
        null,
      ),
    if (categories.contains(Competition.juvenile))
      for (final group in juvenileGroups)
        ?_squadNeed(
          readiness(players.where((p) => p.isJuvenile && p.ageGroup == group)),
          Competition.juvenile,
          group,
        ),
  ];

  return [
    if (sentBack.isNotEmpty)
      TeamNeed(
        kind: TeamNeedKind.playersSentBack,
        count: sentBack.length,
        players: sentBack,
        urgent: true,
      ),
    if (correctionAsked) const TeamNeed(kind: TeamNeedKind.correctionAsked),
    if (waitingScreening.isNotEmpty && screeningPlanned)
      TeamNeed(kind: TeamNeedKind.screening, count: waitingScreening.length),
    if (feeLeft > 0)
      TeamNeed(kind: TeamNeedKind.feeOwed, count: feeLeft, urgent: !feeStarted),
    ...squads,
  ];
}

TeamNeed? _squadNeed(
  SquadReadiness r,
  Competition competition,
  AgeGroup? group,
) => r.isFull
    ? null
    : TeamNeed(
        kind: TeamNeedKind.squadShort,
        competition: competition,
        ageGroup: group,
        readiness: r,
        urgent: !r.canPlay,
      );

/// Squad (TDb, HT4): the numbers on the tiles.
class SquadGlance {
  const SquadGlance({
    required this.division,
    required this.divisionApproved,
    required this.divisionWaiting,
    required this.divisionSentBack,
    required this.juvenileByGroup,
  });

  /// Every Division player on the list (counts against the 30).
  final int division;
  final int divisionApproved;
  final int divisionWaiting;
  final int divisionSentBack;

  /// Juvenile players (any status) per age group.
  final Map<AgeGroup, int> juvenileByGroup;

  int get juvenile => juvenileByGroup.values.fold(0, (a, b) => a + b);

  static SquadGlance of(List<Player> players) {
    final division = players.where((p) => p.category == Competition.division);
    return SquadGlance(
      division: division.length,
      divisionApproved: division.where((p) => p.isApproved).length,
      divisionWaiting: division
          .where((p) => p.status == ApprovalStatus.pending)
          .length,
      divisionSentBack: division
          .where((p) => p.status == ApprovalStatus.rejected)
          .length,
      juvenileByGroup: {
        for (final g in AgeGroup.values)
          g: players.where((p) => p.isJuvenile && p.ageGroup == g).length,
      },
    );
  }
}
