/// A place on Match details to open at (HT): the page scrolls there and
/// lights it up for a moment.
enum MatchSpot { sheets, officials }

class Routes {
  Routes._();

  static String _at(String route, MatchSpot? at) =>
      at == null ? route : '$route?at=${at.name}';

  static MatchSpot? spotOf(Uri uri) =>
      MatchSpot.values.asNameMap()[uri.queryParameters['at']];

  static const startup = '/startup';
  /// R-b: the three intro screens, once per phone, before Log in.
  static const intro = '/intro';
  static const login = '/login';
  static const signUp = '/login/signup';
  static const forgotPassword = '/login/forgot';
  static const verifyEmail = '/verify-email';
  static const welcome = '/welcome';
  static const registerTeam = '/welcome/register';

  /// The FA's area. [admin] itself is the Teams tab.
  static const admin = '/admin';

  /// FA: the Home tab (dashboard), where the FA lands after signing in
  /// (2.12a).
  static const adminHome = '/admin/home';

  /// FA: Season stats (HT7), a page on the Home tab.
  static const adminStats = '/admin/home/stats';

  /// The same page in the team's and the referee's area (Season Stats 2,
  /// D). [mine]: a team opens on My team.
  static String teamStats({bool mine = false}) =>
      '$teamHome/stats${mine ? '?view=mine' : ''}';
  static const refereeStats = '$referee/stats';

  /// A screen opened from a "Needs you" row on Home gets `from=home`, so it
  /// shows a back arrow to Home. Opened from the tabs, it has none.
  static String fromHome(String route) =>
      '$route${route.contains('?') ? '&' : '?'}from=home';
  static bool isFromHome(Uri uri) => uri.queryParameters['from'] == 'home';

  /// A page opened from another tab, or from a full-screen page, carries
  /// `back=` the page it came from, and its ← goes there (3.0f2).
  static String withBack(String route, String back) {
    final uri = Uri.parse(route);
    return uri
        .replace(queryParameters: {...uri.queryParameters, 'back': back})
        .toString();
  }

  static String? backOf(Uri uri) => uri.queryParameters['back'];
  static String adminRequest(String uid) => '/admin/request/$uid';

  /// FA: the teams suspended now (Teams › "suspended", 21 Dec 2026).
  static const adminSuspendedTeams = '/admin/suspended-teams';

  /// FA: Teams with the Changes switch on (2.10b), and all of one team's
  /// changes to decide (2.10c).
  static const adminChanges = '$admin?view=changes';

  /// The exact place a Home tile opens (HT6); [n] is new for every tap, so
  /// the same tile works twice. Teams with the league's teams showing;
  /// Season fees with only who owes; Players with only the squads that
  /// aren't ready; the match reports to review and late.
  static String adminTeamsInLeague(int n) => '$admin?view=league&n=$n';
  static String adminFeesOwing(int n) => '$adminFees?show=owing&n=$n';
  static String adminSquadsNotReady(int n) =>
      '$adminPlayers?show=notReady&n=$n';
  static const adminReports = '/admin/fixtures/reports';
  static String adminTeamChanges(String teamId) => '/admin/changes/$teamId';

  /// The FA corrects an approved team's club details (2.11a)
  static String adminCorrectDetails(String teamId) => '/admin/correct/$teamId';

  /// The FA asks a team to correct something (2.11b); [item] ticks one
  static String adminAskCorrection(String teamId, {String? item}) =>
      item == null ? '/admin/ask/$teamId' : '/admin/ask/$teamId?item=$item';
  static const adminNotifications = '/admin/notifications';

  /// One note's details (3.0f), for the FA and for teams.
  static String adminNote(String id) => '$adminNotifications/note/$id';

  /// An announcement opened from the FA's bell: full-screen above the bell,
  /// not the one in the More tab (so ← goes back to the bell).
  static String adminBellAnnouncement(String id) =>
      '$adminNotifications/announcement/$id';
  static const adminAnnouncements = '/admin/more/announcements';
  static const adminNewAnnouncement = '/admin/more/announcements/new';
  static String adminAnnouncement(String id) =>
      '/admin/more/announcements/view/$id';
  static const adminPlayers = '/admin/players';
  static String adminTeamPlayers(String teamId) => '$adminPlayers/team/$teamId';

  /// FA: Players with the Juvenile switch on, and one team's juvenile
  /// players by age group (2.14b, board J5).
  static const adminPlayersJuvenile = '$adminPlayers?view=juvenile';

  /// FA: one juvenile child, read only (2.14c).
  static String adminJuvenileChild(String playerId) =>
      '$adminPlayers/child/$playerId';
  static String adminTeamJuvenile(String teamId) =>
      '$adminPlayers/team/$teamId/juvenile';
  static String adminPlayer(String playerId) =>
      '$adminPlayers/player/$playerId';

  /// FA: suspend a player for matches (3.1e1, SP1), and everyone
  /// suspended now (SP2). Both full-screen.
  static String adminSuspendPlayer(String playerId) =>
      '$adminPlayers/suspend/$playerId';
  static const adminSuspended = '$adminPlayers/suspended';
  static const adminMore = '/admin/more';
  static const adminPeople = '/admin/more/people';

  /// FA: what every team has paid this season, and one team (2.13c).
  static const adminFees = '/admin/more/fees';

  /// FA: juvenile screening days (2.14b, board J3).
  static const adminScreening = '/admin/more/screening';

  /// FA: screening one child after another on a day (2.14c, board J4).
  /// [childId]: "Screen player" from a child's page puts them first.
  static String adminScreeningDay(String dayId, {String? childId}) =>
      childId == null
      ? '$adminScreening/day/$dayId'
      : '$adminScreening/day/$dayId?child=$childId';

  /// FA: registration switches, squad numbers, season and fee (2.13d).
  static const adminLeagueSettings = '/admin/more/league';
  static String adminTeamFee(String teamId) => '$adminFees/team/$teamId';
  static const adminInvite = '/admin/more/people/invite';
  static String adminInviteReady(String email) =>
      '$adminPeople/invited/${Uri.encodeComponent(email)}';
  static String adminMember(String uid) => '$adminPeople/member/$uid';

  /// FA: the Fixtures tab (3.0a), adding one match, changing one, and
  /// the kits of a match.
  static const adminFixtures = '/admin/fixtures';
  static const adminNewFixture = '/admin/fixtures/new';

  /// FA: "Make the season" (3.0b, G1) and its draft (G2).
  static const adminSeason = '/admin/fixtures/season';
  static const adminSeasonDraft = '/admin/fixtures/season/draft';

  /// FA: Competitions (3.0c1, C1): the leagues, cups and galas; and a new
  /// cup or gala (C2, C2b).
  static const adminCompetitions = '/admin/fixtures/competitions';
  static const adminNewCup = '/admin/fixtures/competitions/new';

  /// FA: a cup's page (3.0c1b, C7) and "Change" (the C2 form, filled in).
  static String adminCup(String id) => '$adminCompetitions/cup/$id';
  static String adminEditCup(String id) => '$adminCompetitions/cup/$id/edit';
  static String adminEditFixture(String id) => '$adminFixtures/edit/$id';
  static String adminFixtureKits(String id) => '$adminFixtures/kits/$id';

  /// Match details (F5, F6), for the FA and for teams.
  static String adminMatch(String id) => '$adminFixtures/match/$id';

  /// FA: appoint officials for a whole matchday (3.5a, MO3).
  static String adminAppointRound(
    String competitionId,
    int round, {
    String? ageGroup,
  }) =>
      '$adminFixtures/officials?c=$competitionId&r=$round'
      '${ageGroup == null ? '' : '&g=$ageGroup'}';
  static String teamMatch(String id, {MatchSpot? at}) =>
      _at('$teamFixtures/match/$id', at);

  /// A played match's result (MT-g): the score, and until the referee's
  /// report is approved (Phase 4) "Result to come".
  static String adminMatchResult(String id) => '$adminFixtures/result/$id';
  static String teamMatchResult(String id) => '$teamFixtures/result/$id';

  /// One team's sheet, read only (3.2): the FA any time, the opponent from
  /// the lock.
  static String adminMatchSheet(String id, String teamId) =>
      '$adminFixtures/match/$id/sheet/$teamId';
  static String teamMatchSheet(String id, String teamId) =>
      '$teamFixtures/match/$id/sheet/$teamId';

  /// The official team sheet as a PDF (3.3): the FA any time, the
  /// appointed officials from the lock.
  static String adminMatchPdf(String id) =>
      '$adminFixtures/match/$id/official-sheet';
  static String refereeMatchPdf(String id) =>
      '$refereeMatches/match/$id/official-sheet';

  /// The main referee's match report (4a1), from kick-off.
  static String refereeMatchReport(String id) =>
      '$refereeMatches/match/$id/report';

  /// The FA checks the referee's report (4c) and reads the commissioner's
  /// (4d5): two tabs; [commissioner] opens on the second.
  static String adminReportReview(String id, {bool commissioner = false}) =>
      '$adminFixtures/match/$id/report${commissioner ? '?tab=commissioner' : ''}';

  /// The FA watches a match (HT6): the live log while they play, then the
  /// referee's report in its place.
  static String adminTimeline(String id) =>
      '$adminFixtures/match/$id/timeline';

  /// The live log from the bench (4a2): the 4th official, or the
  /// commissioner (who may be an FA official, in the FA's area).
  static String refereeLiveLog(String id) => '$refereeMatches/match/$id/live-log';
  static String adminLiveLog(String id) => '$adminFixtures/match/$id/live-log';

  /// The commissioner's players check (3.6b, MC2): from the referee's
  /// area, or the FA's when an FA official is the commissioner.
  static String refereeMatchCheck(String id) =>
      '$refereeMatches/match/$id/check';
  static String adminMatchCheck(String id) =>
      '$adminFixtures/match/$id/check';

  /// The group photo of a player whose face doesn't match (4d7).
  static String refereeGroupPhoto(String id, String teamId) =>
      '$refereeMatches/match/$id/group-photo/$teamId';
  static String adminGroupPhoto(String id, String teamId) =>
      '$adminFixtures/match/$id/group-photo/$teamId';
  static String teamGroupPhoto(String id, String teamId) =>
      '$teamFixtures/match/$id/group-photo/$teamId';

  /// The commissioner's report (4d3), from 2 hours before kick-off.
  static String refereeCommissionerReport(String id) =>
      '$refereeMatches/match/$id/commissioner-report';
  static String adminCommissionerReport(String id) =>
      '$adminFixtures/match/$id/commissioner-report';

  /// Its read-only pages (4d4): the referee's report, the closed live log.
  static String refereeRefereeReport(String id) =>
      '$refereeMatches/match/$id/referee-report';
  static String adminRefereeReport(String id) =>
      '$adminFixtures/match/$id/referee-report';
  static String refereeClosedLog(String id) =>
      '$refereeMatches/match/$id/closed-log';
  static String adminClosedLog(String id) =>
      '$adminFixtures/match/$id/closed-log';

  /// Team: its own sheet as a PDF (3.3b), once saved.
  static String teamMatchPdf(String id) =>
      '$teamFixtures/match/$id/official-sheet';

  /// Team: the team sheet for one match (3.1a2), full screen.
  /// A team sheet; [check] opens it on the Check step ("View sheet"),
  /// [fromLast] with the last sheet's players already in (HT4).
  static String teamSheet(
    String fixtureId, {
    bool check = false,
    bool fromLast = false,
  }) =>
      '$teamFixtures/sheet/$fixtureId'
      '${check
          ? '?view=check'
          : fromLast
          ? '?view=last'
          : ''}';

  /// Team: the Home tab (TDa), where team admins land after signing in.
  static const teamHome = '/team/home';

  /// Team: the Squad tab.
  static const team = '/team';

  /// Squad opened from a Home tile (HT4) on one [side] ("Division", "U15")
  /// and, with [show] (a `SquadFilter` name), only those players. [n] is
  /// new for every tap, so the same tile works twice.
  static String teamSquad(String side, {String? show, required int n}) =>
      '$team?side=$side${show == null ? '' : '&show=$show'}&n=$n';

  /// Team: the Fixtures tab (3.0a) and the kits of one match.
  static const teamFixtures = '/team/fixtures';

  /// Fixtures with Results chosen (Home › Recent results, HT4).
  static String teamResults({required int n}) =>
      '$teamFixtures?list=results&n=$n';
  static String teamFixtureKits(String id) => '$teamFixtures/kits/$id';
  static const teamNotifications = '/team/notifications';
  static String teamNote(String id) => '$teamNotifications/note/$id';
  static String teamAnnouncement(String id) =>
      '/team/notifications/announcement/$id';
  static const teamPositions = '/team/positions';
  static String teamPlayerProfile(String playerId) =>
      '$teamPositions/profile/$playerId';
  static String teamEditPlayerProfile(String playerId) =>
      '$teamPositions/profile/$playerId/edit';
  static const teamMore = '/team/more';
  static const teamProfile = '/team/more/profile';
  static const teamChangeEmail = '/team/more/profile/email';
  static const teamSettings = '/team/more/settings';

  /// The team's season fee, and adding a payment (2.13c).
  static const teamFee = '/team/more/fee';

  /// Team: More › Team profile, the CLUB's page (2.10a, board P1), and
  /// one section to edit straight away (details, colours, kits,
  /// officials). Not [teamProfile], which is the person's My profile.
  static const teamClub = '/team/more/club';
  /// Home ground (4d2): the club's own, and any club's for the FA
  static const teamHomeGround = '$teamClub/ground';
  static String adminHomeGround(String teamId) => '/admin/ground/$teamId';

  static String teamClubEdit(String section) => '$teamClub/edit/$section';

  /// Team profile › "Ask the FA to change" (2.10b, board P2), opened on
  /// one kind: name, shortName, logo or competition.
  static String teamClubAsk(String kind) => '$teamClub/ask?kind=$kind';
  static const teamAddPayment = '/team/more/fee/add';
  static const referee = '/referee';

  /// The referee's area (3.5b): Home (/referee), Matches, More; the bell.
  static const refereeMatches = '/referee/matches';
  static String refereeMatch(String id, {MatchSpot? at}) =>
      _at('$refereeMatches/match/$id', at);

  /// Matches with Played chosen (Home › My season, HT2).
  static const refereePlayed = '$refereeMatches?list=played';
  static const refereeMore = '/referee/more';
  static const refereeNotifications = '/referee/notifications';
  static String refereeNote(String id) => '$refereeNotifications/note/$id';
  static String refereeAnnouncement(String id) =>
      '$refereeNotifications/announcement/$id';
  static const teamPlayer = '/team/player';
  static String player(String playerId) => '$teamPlayer/$playerId';
  static const addPlayer = '/team/add';

  /// Add a juvenile player to an age group (2.14): /team/add?group=U13
  static String addJuvenilePlayer(String group) => '$addPlayer?group=$group';
  static String editPlayer(String playerId) => '/team/player/$playerId/edit';
}
