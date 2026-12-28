// HT6: the FA's Home (mockup ht-home-screens.html, FA admin): the next
// matches, match day with Call and Remind, Needs you, the six tiles, the
// search, and watching a match live.
// To look at the screens: FA_HOME_OUT=folder flutter test this file
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/dashboard/data/dashboard_providers.dart';
import 'package:gedfa_connect/features/dashboard/data/fa_home_providers.dart';
import 'package:gedfa_connect/features/dashboard/domain/dashboard_stats.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_home.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_waiting.dart';
import 'package:gedfa_connect/features/dashboard/presentation/fa_dashboard_screen.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/fa_match_day.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/group_photos/domain/group_photo.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_leaders.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/match_reports/presentation/fa_reports_screen.dart';
import 'package:gedfa_connect/features/match_reports/presentation/fa_timeline_screen.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/notifications/data/reminder_repository.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/screening/data/screening_repository.dart';
import 'package:gedfa_connect/features/suspensions/data/player_suspension_repository.dart';
import 'package:gedfa_connect/features/suspensions/domain/player_suspension.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_match_reports.dart';

// ---------- The season ----------

const _names = {
  'OJO': ('Ojobi Rangers FC', 0xFF1259A8),
  'RUF': ('Royal Unique FC', 0xFFCE1126),
  'AST': ('Asebu Stars', 0xFF00703F),
  'BDU': ('Buduburam United', 0xFFC2410C),
  'NYE': ('Nyanyano Eleven', 0xFF5B3FC4),
  'FET': ('Fetteh Town FC', 0xFFB3122A),
  'AFR': ('Afransi FC', 0xFF0E7490),
  'POT': ('Potsin United', 0xFF475569),
  'RSF': ('Royal Stars FC', 0xFF17345A),
  'GUS': ('Gomoa United', 0xFF8A6A00),
};

KitChoice _kit(KitSlot slot) => KitChoice(
  slot: slot,
  kit: const Kit(
    primary: Colors.blue,
    shorts: Colors.white,
    socks: Colors.blue,
  ),
  raw: const {},
);

FixtureSide _side(String short, {bool juvenile = false}) => FixtureSide(
  id: short.toLowerCase(),
  name: _names[short]!.$1 + (juvenile ? ' B' : ''),
  shortName: short + (juvenile ? ' B' : ''),
  colour: Color(_names[short]!.$2),
);

Fixture _match(
  String home,
  String away,
  DateTime? at,
  String venue, {
  int round = 8,
  AgeGroup? group,
  MatchResult? result,
  FixtureStatus status = FixtureStatus.scheduled,
}) => Fixture(
  id: '$home-$away${group?.label ?? ''}',
  season: '2026-27',
  competitionId: group == null
      ? '2026-27_division-league'
      : '2026-27_juvenile-league',
  category: group == null ? Competition.division : Competition.juvenile,
  ageGroup: group,
  round: round,
  home: _side(home, juvenile: group != null),
  away: _side(away, juvenile: group != null),
  kits: MatchKits(
    home: _kit(KitSlot.home),
    away: _kit(KitSlot.away),
    homeGk: _kit(KitSlot.goalkeeper),
    awayGk: _kit(KitSlot.goalkeeper),
  ),
  kickoffAt: at,
  venue: venue,
  status: status,
  result: result,
);

MatchResult _score(int home, int away, {bool approved = false}) =>
    MatchResult(score: (home: home, away: away), isApproved: approved);

DateTime _sat(int hour, [int minute = 0]) => DateTime(2027, 1, 2, hour, minute);

final _saturday = [
  _match('AST', 'BDU', _sat(13), 'Asebu Park'),
  _match('NYE', 'FET', _sat(13), 'Nyanyano Park'),
  _match('AFR', 'POT', _sat(15), 'Afransi Park'),
  _match('RSF', 'GUS', _sat(15), 'Royal Park'),
  _match('OJO', 'RUF', _sat(15), 'Ojobi Park'),
];
final _season = [
  _match(
    'GUS',
    'NYE',
    DateTime(2026, 12, 30, 15, 30),
    'Potsin Park',
    group: AgeGroup.u13,
  ),
  _match(
    'RUF',
    'AST',
    DateTime(2026, 12, 30, 15, 30),
    'Royal Park',
    group: AgeGroup.u13,
  ),
  ..._saturday,
  _match(
    'OJO',
    'AFR',
    DateTime(2027, 1, 6, 15, 30),
    'Ojobi Park',
    group: AgeGroup.u15,
  ),
  _match(
    'POT',
    'GUS',
    DateTime(2027, 1, 6, 10),
    'Potsin Park',
    group: AgeGroup.u17,
  ),
];

AppointedOfficial _who(String uid, String name) =>
    AppointedOfficial(uid: uid, name: name);

MatchOfficials _crew(
  Fixture f, {
  String referee = 'Kwame Addo',
  Map<OfficialPlace, AppointedOfficial>? places,
  Map<String, String> cant = const {},
}) => MatchOfficials(
  fixtureId: f.id,
  places:
      places ??
      {
        OfficialPlace.referee: _who('ref', referee),
        OfficialPlace.assistant2: _who('yb', 'Yaw Boadu'),
        OfficialPlace.fourth: _who('ns', 'Nana Sam'),
      },
  cantMake: cant,
);

Map<String, MatchOfficials> _officials({
  String? cant,
  bool afransi = true,
  bool bench = true,
}) => {
  for (final f in _season)
    if (f.id != 'GUS-NYEU13' && (afransi || f.id != 'AFR-POT'))
      f.id: f.id == 'RSF-GUS'
          ? _crew(
              f,
              cant: {'yb': ?cant},
              places: bench
                  ? null
                  : {OfficialPlace.referee: _who('ref', 'Kwame Addo')},
            )
          : _crew(f),
};

Set<SheetKey> _sheets({Set<String> missing = const {'pot'}}) => {
  for (final f in _season)
    for (final s in [f.home, f.away])
      if (!missing.contains(s.id)) (f.id, s.id),
};

const _kitOne = Kit(
  primary: Colors.blue,
  shorts: Colors.white,
  socks: Colors.blue,
);

List<Team> get _teams => [
  for (final e in _names.entries)
    Team(
      id: e.key.toLowerCase(),
      name: e.value.$1,
      shortName: e.key,
      town: 'Gomoa',
      categories: Competition.values.toSet(),
      adminUids: const [],
      requestUid: 'club-${e.key}',
    ),
];

List<TeamRequest> get _requests => [
  for (final e in _names.entries)
    TeamRequest(
      uid: 'club-${e.key}',
      teamName: e.value.$1,
      shortName: e.key,
      town: 'Gomoa',
      homeGround: 'Park',
      homeKit: _kitOne,
      awayKit: _kitOne,
      goalkeeperKit: _kitOne,
      status: ApprovalStatus.approved,
      categories: Competition.values.toSet(),
      officials: [
        const Official(
          role: OfficialRole.headCoach,
          name: 'Ato Coach',
          phone: '0240000001',
        ),
        if (e.key == 'POT')
          const Official(
            role: OfficialRole.teamManager,
            name: 'Kofi Mensah',
            phone: '0240000002',
          ),
      ],
    ),
];

Player _player(String id, String name, {AgeGroup? group}) => Player(
  id: id,
  teamId: 'ruf',
  teamName: 'Royal Unique FC',
  category: group == null ? Competition.division : Competition.juvenile,
  ageGroup: group,
  fullName: name,
  dob: DateTime(2000),
  position: Position.values.first,
  jerseyNo: 11,
  status: ApprovalStatus.approved,
  playerCode: 'GE26-0011',
);

// ---------- What waits, the numbers, the leaders ----------

final _oldLate = _match(
  'NYE',
  'AFR',
  DateTime(2026, 12, 26, 15),
  'Nyanyano Park',
  round: 7,
);
final _toReview = _match(
  'BDU',
  'GUS',
  DateTime(2026, 12, 26, 13),
  'Buduburam Park',
  round: 7,
  result: _score(1, 1),
);

FaWaiting _waiting({bool reports = true}) => FaWaiting(
  newTeams: 0,
  teamChanges: 1,
  players: 6,
  screening: 9,
  payments: 2,
  correctionsBack: 1,
  oldestPlayer: DateTime(2026, 12, 26, 9),
  paymentTeams: 2,
  paymentAmount: 450,
  lateReports: [
    if (reports) ReportDuty(_oldLate, referee: _who('yb', 'Yaw Boadu')),
  ],
  reportsToReview: [
    if (reports) ...[
      (fixtureId: _toReview.id, sentAt: DateTime(2026, 12, 27, 10)),
      (fixtureId: 'other', sentAt: DateTime(2026, 12, 28, 10)),
    ],
  ],
);

UnreadReport _unread(String id, {bool poor = false}) => (
  fixtureId: id,
  sent: SentCommissionerReport(
    report: CommissionerReport(
      answers: poor
          ? const {Ask.pitch: Answer.poor, Ask.aed: Answer.notThere}
          : const {Ask.pitch: Answer.good},
    ),
    status: CommissionerStatus.submitted,
    writerName: 'Efua Quansah',
    writerId: 'c1',
    signedAt: DateTime(2026, 12, 27, 9),
    sentAt: DateTime(2026, 12, 27, 9),
  ),
);

const _stats = DashboardStats(
  teams: 10,
  bothCompetitions: 4,
  suspended: 0,
  division: 214,
  juvenile: 92,
  approvedThisWeek: 7,
  waitingDivision: 6,
  waitingJuvenile: 9,
  juvenileByGroup: {AgeGroup.u13: 26, AgeGroup.u15: 38, AgeGroup.u17: 28},
  divisionPositions: {
    PositionGroup.gk: 24,
    PositionGroup.def: 74,
    PositionGroup.mid: 70,
    PositionGroup.fwd: 46,
  },
  juvenilePositions: {
    PositionGroup.gk: 12,
    PositionGroup.def: 30,
    PositionGroup.mid: 30,
    PositionGroup.fwd: 20,
  },
  collected: 7600,
  due: 10000,
  owing: 3,
  divisionTeams: 10,
  squadsReady: 8,
  squadSize: 18,
  notReady: ['AFR', 'POT'],
);

const _leaders = SeasonLeaders(
  scorer: (name: 'F. Baah', count: 8, others: 0),
  assists: (name: 'E. Amoah', count: 4, others: 1),
  cleanSheets: (name: 'POT', count: 3, others: 0),
  attack: (name: 'RUF', count: 17, others: 0),
  defence: (name: 'RSF', count: 5, others: 0),
);

final _ban = PlayerSuspension(
  id: 's1',
  playerId: 'p1',
  playerName: 'Kojo Red',
  teamId: 'afr',
  teamName: 'Afransi FC',
  season: '2026-27',
  competition: const BanCompetition.division(),
  reason: BanReason.values.first,
  matches: 1,
  fixtureIds: const ['x'],
);

// ---------- Fakes ----------

class _Reminders implements ReminderRepository {
  _Reminders([Map<String, DateTime>? last]) : last = {...?last};

  final Map<String, DateTime> last;
  final sent = <String>[];
  Object? error;
  DateTime now = _sat(13, 30);
  final _changes = StreamController<Map<String, DateTime>>.broadcast();

  void _send(String key) {
    if (error case final e?) throw e;
    sent.add(key);
    last[key] = now;
    _changes.add({...last});
  }

  @override
  Future<void> remindSheet(Fixture f, FixtureSide side) async =>
      _send(ReminderRepository.sheetKey(f.id, side.id));

  @override
  Future<void> remindReport(ReportDuty duty) async =>
      _send(ReminderRepository.reportKey(duty.fixture.id, duty.person.uid));

  @override
  Stream<Map<String, DateTime>> watchToday(NotificationKind kind) async* {
    yield {...last};
    yield* _changes.stream;
  }
}

class _Sheets implements TeamSheetRepository {
  _Sheets(this.saved);

  final Set<SheetKey>? saved;

  @override
  Stream<Set<(String, String)>> watchSaved(List<String> ids) => saved == null
      ? Stream.error(StateError('permission-denied'))
      : Stream.value({
          for (final s in saved!)
            if (ids.contains(s.$1)) s,
        });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// One match's log each: the real one gives every match its own.
class _Logs implements LiveLogRepository {
  _Logs(this.logs);

  final Map<String, LiveLog> logs;

  @override
  Stream<LiveLog?> watch(String fixtureId) => Stream.value(logs[fixtureId]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _quansah = MatchEvent(
  id: 1,
  type: MatchEventType.goal,
  teamId: 'ast',
  playerId: 'ast9',
  assistId: 'ast7',
  minute: 12,
);
const _donkor = MatchEvent(
  id: 2,
  type: MatchEventType.card,
  teamId: 'bdu',
  playerId: 'bdu5',
  minute: 21,
);
const _log = LiveLog(events: {1: _quansah, 2: _donkor}, byName: 'Nana Sam');

TeamSheet _sheet(String fixtureId, String team) => TeamSheet(
  fixtureId: fixtureId,
  teamId: team,
  category: Competition.division,
  starters: [for (var i = 1; i <= 11; i++) '$team$i'],
  numbers: {for (var i = 1; i <= 11; i++) '$team$i': i},
  players: {
    for (var i = 1; i <= 11; i++)
      '$team$i': SheetPlayer(
        id: '$team$i',
        name: 'Kojo Quansah',
        position: 'FWD',
        usual: i,
      ),
  },
);

// ---------- The screen ----------

const _phone = Size(390, 3200);
final _normal = DateTime(2026, 12, 29, 9, 40);

Future<GoRouter> _pump(
  WidgetTester tester,
  DateTime now, {
  Size size = _phone,
  Brightness look = Brightness.light,
  double text = 1,
  List<Fixture>? season,
  Map<String, MatchOfficials>? officials,
  Set<SheetKey>? sheets,
  bool sheetsUnread = false,
  FaWaiting? waiting,
  List<WaitingReport> toReview = const [],
  List<UnreadReport> toRead = const [],
  List<ReportDuty> lateCommissioners = const [],
  List<PhotoDuty> latePhotos = const [],
  _Reminders? reminders,
  Map<String, LiveLog> logs = const {},
  FakeReports? reports,
  String at = Routes.adminHome,
  String? picture,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  Widget page(BuildContext _, GoRouterState s) => Text('page ${s.uri}');
  final router = GoRouter(
    initialLocation: at,
    routes: [
      GoRoute(
        path: Routes.adminHome,
        builder: (_, _) => const FaDashboardScreen(),
      ),
      GoRoute(
        path: Routes.adminReports,
        builder: (_, _) => const FaReportsScreen(),
      ),
      GoRoute(
        path: '/admin/fixtures/match/:id/timeline',
        builder: (_, s) => FaTimelineScreen(fixtureId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/admin', builder: page),
      GoRoute(path: '/admin/:a', builder: page),
      GoRoute(path: '/admin/:a/:b', builder: page),
      GoRoute(path: '/admin/:a/:b/:c', builder: page),
      GoRoute(path: '/admin/:a/:b/:c/:d', builder: page),
    ],
  );
  final all = season ?? _season;
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: [
        groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
        sharedPreferencesProvider.overrideWithValue(prefs),
        isOnlineProvider.overrideWith((ref) => Stream.value(true)),
        minuteProvider.overrideWithValue(now),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            const AppUser(
              uid: 'fa1',
              role: UserRole.faAdmin,
              displayName: 'Isaac Otabil',
            ),
          ),
        ),
        currentUserProvider.overrideWith((ref) => Stream.value(null)),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(const LeagueSettings()),
        ),
        faWaitingProvider.overrideWithValue(AsyncData(waiting ?? _waiting())),
        dashboardStatsProvider.overrideWithValue(const AsyncData(_stats)),
        seasonLeadersProvider.overrideWithValue(const AsyncData(_leaders)),
        reportCountsProvider.overrideWithValue(
          const ReportCounts(approved: 32, played: 35, toReview: 2, late_: 1),
        ),
        faBansProvider.overrideWithValue({
          for (final id in ['a', 'b'])
            id: BanStatus(
              suspension: _ban,
              left: 1,
              toMiss: const [],
              notInCalendar: 0,
              returnMatch: _saturday.last,
            ),
        }),
        seasonFixturesProvider.overrideWith((ref) => Stream.value(all)),
        fixtureProvider.overrideWith(
          (ref, id) => Stream.value(all.where((f) => f.id == id).firstOrNull),
        ),
        seasonOfficialsProvider.overrideWith(
          (ref) => Stream.value(officials ?? _officials()),
        ),
        teamSheetRepositoryProvider.overrideWithValue(
          _Sheets(sheetsUnread ? null : sheets ?? _sheets()),
        ),
        teamSheetProvider.overrideWith(
          (ref, key) => Stream.value(_sheet(key.$1, key.$2)),
        ),
        reportsToReviewProvider.overrideWith((ref) => Stream.value(toReview)),
        reportsToReadProvider.overrideWithValue(AsyncData(toRead)),
        lateCommissionerReportsProvider.overrideWithValue(lateCommissioners),
        latePhotosProvider.overrideWithValue(latePhotos),
        matchReportRepositoryProvider.overrideWithValue(
          reports ?? FakeReports(),
        ),
        liveLogRepositoryProvider.overrideWithValue(_Logs(logs)),
        reminderRepositoryProvider.overrideWithValue(reminders ?? _Reminders()),
        personPhoneProvider.overrideWith((ref, uid) => Stream.value(null)),
        allTeamsProvider.overrideWith((ref) => Stream.value(_teams)),
        allTeamRequestsProvider.overrideWith((ref) => Stream.value(_requests)),
        allPlayersProvider.overrideWith(
          (ref) => Stream.value([
            _player('p1', 'Kofi Owusu'),
            _player('p2', 'Kofi Essel', group: AgeGroup.u15),
            _player('p3', 'Ama Serwaa'),
          ]),
        ),
        upcomingScreeningsProvider.overrideWith((ref) => Stream.value([])),
        unreadCountProvider.overrideWithValue(3),
        myAudienceProvider.overrideWithValue('fa'),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: look == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
        routerConfig: router,
        builder: (context, child) => RepaintBoundary(
          key: const ValueKey('picture'),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(text),
              // The live dot beats for ever: still here
              disableAnimations: true,
            ),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final error = tester.takeException();
  expect(
    error,
    isNull,
    reason: error is FlutterError ? error.toStringDeep() : '$error',
  );
  await _picture(tester, picture);
  return router;
}

Future<void> _picture(WidgetTester tester, String? name) async {
  final out = Platform.environment['FA_HOME_OUT'];
  if (out == null || name == null) return;
  final box = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('picture')),
  );
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 1);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

double _y(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

String _here(GoRouter r) => r.state.uri.toString();

/// Without `back=` (these small routes have no tabs to lie on).
String _page(GoRouter r) => r.state.uri.path;

void main() {
  // ---------- The pure half ----------

  group('next matchdays', () {
    test('each competition once, by real date, the soonest first', () {
      final days = nextDays(
        nextMatchdayMatches(_season, _normal),
        _officials(afransi: false, bench: false),
        _sheets(),
      );
      expect([for (final d in days) d.date.day], [30, 2, 6]);
      expect(days[0].groups.single.title, 'Juvenile U13 · 2 matches');
      expect(days[0].bad, 1);
      final division = days[1].groups.single;
      expect(division.title, 'Division · Matchday 8 · 5 matches');
      expect(division.times, '1:00 and 3:00 pm');
      // AFR v POT: no referee; RSF v GUS: nobody for the live log
      expect(division.bad, 2);
      expect(division.officialsReady, 3);
      expect(division.sheets, 9);
      expect(
        [for (final p in division.problems) p.text(_normal)],
        ['No referee yet', 'No 4th official or commissioner'],
      );
      expect(
        [for (final g in days[2].groups) g.name],
        ['Juvenile U17', 'Juvenile U15'],
      );
    });

    test('a match moved to midweek does not hide the full matchday', () {
      final all = [
        _match(
          'AST',
          'RSF',
          DateTime(2026, 12, 30, 15),
          'Asebu Park',
          round: 3,
        ),
        for (final (h, a) in [('OJO', 'RUF'), ('BDU', 'FET'), ('POT', 'GUS')])
          _match(h, a, DateTime(2026, 11, 7, 15), 'Park', round: 3),
        ..._saturday,
      ];
      final days = nextDays(nextMatchdayMatches(all, _normal), const {}, null);
      expect([for (final d in days) d.date.day], [30, 2]);
      // The sheets couldn't be read: no number, never "0 of 10"
      expect(days.last.groups.single.sheets, isNull);
    });

    test('cancelled and postponed matches are not there', () {
      final all = [
        _match(
          'OJO',
          'RUF',
          _sat(15),
          'Ojobi Park',
          status: FixtureStatus.cancelled,
        ),
        _match(
          'AST',
          'BDU',
          null,
          'Asebu Park',
          status: FixtureStatus.postponed,
        ),
      ];
      expect(nextMatchdayMatches(all, _normal), isEmpty);
      expect(nextDays(const [], const {}, const {}), isEmpty);
    });
  });

  group('match day', () {
    List<DayMatch> day(
      DateTime now, {
      List<Fixture>? all,
      String? cant,
      Set<SheetKey>? sheets,
      Set<String>? toReview,
      int ago = 0,
    }) => dayMatches(
      all ?? _season,
      _officials(cant: cant),
      sheets ?? _sheets(),
      toReview,
      now,
      daysAgo: ago,
    );

    test('problems on top, then playing, then ready', () {
      final m = day(_sat(13, 30), cant: 'I am ill');
      expect(
        [for (final d in m) (d.fixture.id, d.stage)],
        [
          ('AFR-POT', DayStage.needsYou),
          ('RSF-GUS', DayStage.needsYou),
          ('AST-BDU', DayStage.playing),
          ('NYE-FET', DayStage.playing),
          ('OJO-RUF', DayStage.ready),
        ],
      );
      expect(
        m[0].problems.single.text(_sat(13, 30)),
        'Potsin United has no team sheet. It locks in 30 min',
      );
      expect(
        m[1].problems.single.text(_sat(13, 30)),
        "Yaw Boadu can't make it (Assistant 2)",
      );
      expect(dayNumbers(m), [
        (2, 'need you now'),
        (2, 'playing'),
        (1, 'ready for 3:00'),
      ]);
      expect(matchDayLabel(m), 'MATCH DAY · DIVISION · MATCHDAY 8');
    });

    test('after the lock: only a call is left', () {
      final m = day(_sat(14, 5));
      expect(m.first.problems.single.kind, ProblemKind.lockedNoSheet);
      expect(
        m.first.problems.single.text(_sat(14, 5)),
        'Locked. Potsin United saved no sheet',
      );
      expect(m.last.isLocked, isTrue);
    });

    test('sheets that could not be read are never "no sheet"', () {
      final m = dayMatches(_season, _officials(), null, null, _sat(13, 30));
      expect(m.where((d) => d.stage == DayStage.needsYou), isEmpty);
    });

    test('reports: sent, waiting, sent back, approved, late', () {
      final all = [
        _match('AST', 'BDU', _sat(13), 'P', result: _score(2, 1)),
        _match('NYE', 'FET', _sat(13), 'P', result: _score(0, 0)),
        _match(
          'OJO',
          'RUF',
          _sat(15),
          'P',
          result: _score(2, 1, approved: true),
        ),
        _match('RSF', 'GUS', _sat(15), 'P'),
      ];
      final evening = day(_sat(17, 30), all: all, toReview: {'AST-BDU'});
      expect(
        {for (final d in evening) d.fixture.id: d.stage},
        {
          'AST-BDU': DayStage.reportSent,
          'NYE-FET': DayStage.waiting,
          'OJO-RUF': DayStage.done,
          'RSF-GUS': DayStage.waiting,
        },
      );
      final sunday = DateTime(2027, 1, 3, 18);
      final yesterday = day(sunday, all: all, toReview: const {}, ago: 1);
      expect(yesterday.first.fixture.id, 'RSF-GUS');
      expect(
        yesterday.first.problems.single.text(sunday),
        'The report was due at 5:00 pm',
      );
    });

    test('Division and Juvenile, and the age groups that play', () {
      final both = [
        ..._saturday,
        _match('OJO', 'FET', _sat(13), 'P', group: AgeGroup.u13),
        _match('GUS', 'AST', _sat(16), 'P', group: AgeGroup.u17),
      ];
      final m = dayMatches(both, const {}, const {}, null, _sat(9));
      expect(byCompetition(m).keys, Competition.values);
      expect(byAgeGroup(byCompetition(m)[Competition.juvenile]!).keys, [
        'U13',
        'U17',
      ]);
      expect(matchDayLabel(m), 'MATCH DAY · DIVISION AND JUVENILE');
    });
  });

  test('Remind rests for 10 minutes and says when it was', () {
    final at = _sat(13, 32);
    expect(isResting(at, _sat(13, 41)), isTrue);
    expect(isResting(at, _sat(13, 42)), isFalse);
    expect(isResting(null, at), isFalse);
    expect(
      reminderLine(at, at),
      'Last reminder: 1:32 pm, just now. Again from 1:42 pm',
    );
    expect(reminderLine(at, _sat(13, 50)), 'Reminded at 1:32 pm');
    expect(reminderLine(null, at), 'No reminder sent yet');
    expect(
      reminderLine(null, _sat(18), byApp: _sat(17)),
      'Reminded by the app at 5:00 pm',
    );
  });

  test("a club's own card: today's last reminder of that match", () {
    AppNotification note(String id, DateTime at, {String match = 'm1'}) =>
        AppNotification(
          id: id,
          audience: 'team:pot',
          kind: NotificationKind.sheetReminder,
          teamId: 'pot',
          teamName: 'Potsin United',
          names: const ['AFR v POT — It locks at 2:00 pm.'],
          count: 1,
          updatedAt: at,
          targetId: match,
        );
    expect(
      remindedOf(
        [
          note('a', _sat(12, 50)),
          note('b', _sat(13, 5)),
          note('c', _sat(13, 20), match: 'm2'),
          note('d', DateTime(2027)),
        ],
        'm1',
        _sat(13, 30),
      ),
      _sat(13, 5),
    );
    expect(remindedOf(const [], 'm1', _sat(13)), isNull);
    // The bell's words: what it is about, and the line with the time
    final n = note('a', _sat(13));
    expect(n.title, 'GEDFA reminds you: AFR v POT has no team sheet from you');
    expect(n.body, contains('It locks at 2:00 pm.'));
  });

  test('small words', () {
    expect(comeBackLine(const [], _normal), 'Nobody is suspended');
    expect(
      comeBackLine([_sat(15), _sat(13), null], _normal),
      '2 come back this Saturday',
    );
    expect(comeBackLine([null], _normal), 'Their return match has no date yet');
    expect(someNames(['AFR', 'POT']), 'AFR and POT');
    expect(someNames(['A', 'B', 'C', 'D', 'E']), 'A, B and 3 more');
    expect(
      waitedLine(DateTime(2026, 12, 26), _normal),
      'Oldest has waited 3 days',
    );
    expect(sentWhen(DateTime(2026, 12, 27, 23), _normal), 'sent Sunday');
    expect(sentWhen(DateTime(2026, 12, 29, 1), _normal), 'sent today');
  });

  test('Season stats: approved reports only, own goals never, ties', () {
    const goal = _quansah;
    const own = MatchEvent(
      id: 5,
      type: MatchEventType.goal,
      teamId: 'ast',
      playerId: 'bdu4',
      minute: 60,
      goal: GoalKind.own,
    );
    final squad = ReportSquad.fromSheet(_sheet('AST-BDU', 'ast'));
    MatchReport report(String id) => MatchReport(
      fixtureId: id,
      homeId: 'ast',
      awayId: 'bdu',
      events: const [goal, own],
      squads: {'ast': squad},
    );
    final matches = [
      _match('AST', 'BDU', _sat(13), 'P', result: _score(2, 0, approved: true)),
      _match('NYE', 'FET', _sat(13), 'P', result: _score(5, 0)),
    ];
    final l = SeasonLeaders.of(matches, [report('AST-BDU'), report('else')]);
    expect(l.scorer, (name: 'K. Quansah', count: 1, others: 0));
    expect(l.assists?.count, 1);
    expect(l.cleanSheets, (name: 'AST', count: 1, others: 0));
    expect(l.attack, (name: 'AST', count: 2, others: 0));
    expect(l.defence, (name: 'AST', count: 0, others: 0));
    expect(SeasonLeaders.of(const [], const []).scorer, isNull);
  });

  test('squads not ready: approved Division players only', () {
    final ready = [
      for (var i = 0; i < 18; i++) _player('d$i', 'P $i'),
      for (var i = 0; i < 18; i++) _player('j$i', 'J $i', group: AgeGroup.u15),
    ];
    final left = DashboardStats.squadsNotReady(_teams, ready, 18);
    expect(left.any((t) => t.shortName == 'RUF'), isFalse);
    expect(left.length, 9);
    expect(DashboardStats.squadsNotReady(_teams, ready.skip(1), 18).length, 10);
  });

  test('whom to call: the manager, else the first with a phone', () {
    const coach = Official(role: OfficialRole.headCoach, name: 'C', phone: '1');
    const manager = Official(
      role: OfficialRole.teamManager,
      name: 'M',
      phone: '2',
    );
    const silent = Official(
      role: OfficialRole.teamManager,
      name: 'S',
      phone: ' ',
    );
    expect(contactOf([coach, manager]), manager);
    expect(contactOf([silent, coach]), coach);
    expect(contactOf([silent]), isNull);
  });

  // ---------- Another day ----------

  final normalOfficials = _officials(afransi: false, bench: false);

  testWidgets('another day: the order, Needs you, the first date', (
    tester,
  ) async {
    final router = await _pump(
      tester,
      _normal,
      officials: normalOfficials,
      season: [..._season, _oldLate, _toReview],
      picture: 'normal',
    );
    final order = [
      'Needs you',
      'Next matches',
      'League at a glance',
      'Players',
      'Season stats',
    ];
    for (var i = 1; i < order.length; i++) {
      expect(_y(tester, order[i - 1]) < _y(tester, order[i]), isTrue);
    }
    expect(find.text('Tuesday, 29 December · Season 2026/27'), findsOneWidget);
    expect(find.text('Coming later'), findsNothing);
    expect(find.text('1 match report is late'), findsOneWidget);
    expect(find.text('NYE v AFR · Yaw Boadu, 40 h late'), findsOneWidget);
    expect(find.text('Oldest: BDU v GUS, sent Sunday'), findsOneWidget);
    expect(find.text('GH₵ 450 from 2 teams'), findsOneWidget);
    expect(find.text('22 waiting'), findsOneWidget);
    // What can wait is folded; a tap shows it
    expect(find.text('Waiting for screening'), findsNothing);
    await tester.tap(find.text('11 more can wait'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting for screening'), findsOneWidget);
    expect(find.text('Corrections sent back'), findsOneWidget);
    // The dates
    expect(find.text('Wed 30 Dec'), findsOneWidget);
    expect(find.text('Wednesday 30 December'), findsOneWidget);
    expect(find.text('tomorrow'), findsOneWidget);
    expect(find.text('No referee yet'), findsWidgets);
    await tester.tap(find.text('Sat 2 Jan'));
    await tester.pumpAndSettle();
    expect(find.text('3 of 5'), findsOneWidget);
    expect(find.text('9 of 10'), findsOneWidget);
    await tester.tap(find.text('Appoint officials').at(1));
    await tester.pumpAndSettle();
    expect(
      _here(router),
      startsWith('/admin/fixtures/officials?c=2026-27_division-league&r=8'),
    );
  });

  testWidgets('two competitions on one date: pills inside the date', (
    tester,
  ) async {
    await _pump(tester, _normal);
    await tester.tap(find.text('Wed 6 Jan'));
    await tester.pumpAndSettle();
    expect(find.text('Juvenile U17 · 1 match'), findsOneWidget);
    await tester.tap(find.text('Juvenile U15').first);
    await tester.pumpAndSettle();
    expect(find.text('Juvenile U15 · 1 match'), findsOneWidget);
    expect(find.text('See the officials'), findsWidgets);
  });

  testWidgets('sheets that cannot be read: "not loaded", no made-up number', (
    tester,
  ) async {
    await _pump(tester, _normal, sheetsUnread: true);
    expect(find.text('not loaded'), findsWidgets);
    expect(find.textContaining('has no team sheet'), findsNothing);
  });

  testWidgets('the six tiles open the exact place', (tester) async {
    for (final (tile, place) in [
      ('Teams', '/admin?view=league&n='),
      ('Fees collected', '/admin/more/fees?show=owing&n='),
      ('Squads ready', '/admin/players?show=notReady&n='),
      ('Suspended players', '/admin/players/suspended'),
    ]) {
      final router = await _pump(tester, _normal);
      await tester.ensureVisible(find.text(tile));
      await tester.tap(find.text(tile));
      await tester.pumpAndSettle();
      expect(_here(router), startsWith(place), reason: tile);
    }
    await _pump(tester, _normal);
    expect(find.text('76% · 3 teams still owe'), findsOneWidget);
    expect(find.text('Not yet: AFR and POT'), findsOneWidget);
    expect(find.text('Division league · 2 to review, 1 late'), findsOneWidget);
    expect(find.text('2 come back this Saturday'), findsOneWidget);
    expect(
      find.text('214 Division · 92 Juvenile · 7 this week'),
      findsOneWidget,
    );
  });

  testWidgets('one Players tile: Competition or Position', (tester) async {
    await _pump(tester, _normal);
    expect(find.text('306 approved'), findsOneWidget);
    expect(find.text('Goalkeepers · GK'), findsNothing);
    await tester.tap(find.text('Position'));
    await tester.pumpAndSettle();
    expect(find.text('306 approved'), findsNothing);
    expect(find.text('Goalkeepers · GK'), findsOneWidget);
    expect(find.text('214 Division players'), findsOneWidget);
    await _picture(tester, 'position');
  });

  testWidgets('Season stats: a name and a number, ties counted', (
    tester,
  ) async {
    await _pump(tester, _normal);
    expect(find.text('F. Baah'), findsOneWidget);
    expect(find.text('E. Amoah +1'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
  });

  // ---------- Match day ----------

  testWidgets('match day: three numbers, Today first, the live score', (
    tester,
  ) async {
    final router = await _pump(
      tester,
      _sat(13, 30),
      officials: _officials(cant: 'I am ill'),
      logs: {'AST-BDU': _log},
      reminders: _Reminders({'AFR-POT team:pot': _sat(13, 5)}),
      waiting: _waiting(reports: false),
      picture: 'matchday',
    );
    expect(find.text('MATCH DAY · DIVISION · MATCHDAY 8'), findsOneWidget);
    expect(find.text('Saturday, 2 January · 5 matches today'), findsOneWidget);
    expect(find.text('need you now'), findsOneWidget);
    final order = [
      'Today',
      'Coming up',
      'Also waiting',
      'Season stats',
      'League at a glance',
      'Players',
    ];
    for (var i = 1; i < order.length; i++) {
      expect(_y(tester, order[i - 1]) < _y(tester, order[i]), isTrue);
    }
    expect(find.text('Reminded at 1:05 pm'), findsOneWidget);
    expect(find.text('AST 1–0 BDU'), findsOneWidget);
    expect(find.text("31' · Asebu Park"), findsOneWidget);
    expect(find.text('Live, not final'), findsOneWidget);
    // Nobody wrote anything for the other one: no made-up 0–0
    expect(find.text('NYE v FET'), findsOneWidget);
    expect(find.text('Nothing logged yet · Nyanyano Park'), findsOneWidget);
    expect(find.text('Ojobi Park · K. Addo'), findsOneWidget);
    expect(find.text('Juvenile U17, Juvenile U15'), findsOneWidget);
    expect(find.text('19, not urgent'), findsOneWidget);
    await tester.tap(find.text('Watch').first);
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminTimeline('AST-BDU'));
  });

  testWidgets('Remind: one note, then the button rests', (tester) async {
    final reminders = _Reminders();
    await _pump(tester, _sat(13, 30), reminders: reminders);
    expect(find.text('No reminder sent yet'), findsOneWidget);
    await tester.tap(find.text('Remind'));
    await tester.pump();
    await tester.pump();
    expect(reminders.sent, ['AFR-POT team:pot']);
    expect(find.text('Reminded'), findsOneWidget);
    expect(find.textContaining('Again from 1:40 pm'), findsOneWidget);
    await tester.tap(find.text('Reminded'), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 6));
    expect(reminders.sent.length, 1);
    await _picture(tester, 'reminded');
  });

  testWidgets('a reminder that is refused says so and can be tried again', (
    tester,
  ) async {
    final reminders = _Reminders()..error = StateError('no');
    await _pump(tester, _sat(13, 30), reminders: reminders);
    await tester.tap(find.text('Remind'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Remind'), findsOneWidget);
    expect(find.text('Reminded'), findsNothing);
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('Call with no number says how it gets there', (tester) async {
    await _pump(
      tester,
      _sat(13, 30),
      officials: _officials(cant: 'ill'),
      sheets: _sheets(missing: const {}),
    );
    await tester.tap(find.text('Call').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.textContaining('No phone number yet. Yaw Boadu'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('after the lock: Call only, and "Both sheets saved"', (
    tester,
  ) async {
    await _pump(tester, _sat(14, 5), picture: 'locked');
    expect(find.text('Locked. Potsin United saved no sheet'), findsOneWidget);
    expect(find.text('Remind'), findsNothing);
    expect(find.text('Both sheets saved'), findsNWidgets(2));
  });

  List<Fixture> played() => [
    _match('AST', 'BDU', _sat(13), 'Asebu Park', result: _score(2, 1)),
    _match('NYE', 'FET', _sat(13), 'Nyanyano Park', result: _score(0, 0)),
    _match('OJO', 'RUF', _sat(15), 'Ojobi Park'),
  ];

  testWidgets('the scores come in: Review, and the hours left', (tester) async {
    final router = await _pump(
      tester,
      _sat(18),
      season: played(),
      toReview: [
        (fixtureId: 'AST-BDU', sentAt: _sat(15, 20)),
        (fixtureId: 'NYE-FET', sentAt: _sat(15, 30)),
      ],
      waiting: FaWaiting(
        newTeams: 0,
        teamChanges: 0,
        players: 0,
        screening: 0,
        payments: 0,
        correctionsBack: 0,
        reportsToReview: [(fixtureId: 'AST-BDU', sentAt: _sat(15, 20))],
      ),
      picture: 'reports',
    );
    expect(find.text('Report sent, 2–1'), findsOneWidget);
    expect(find.text('Waiting for the report'), findsOneWidget);
    expect(find.text('23 h left'), findsOneWidget);
    // It is in the list already: not once more under it
    expect(find.text('All caught up'), findsOneWidget);
    await tester.tap(find.text('Review').first);
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminReportReview('AST-BDU'));
  });

  testWidgets('the day after: Yesterday, until every report is approved', (
    tester,
  ) async {
    final sunday = DateTime(2027, 1, 3, 18);
    final season = [
      _match('RSF', 'GUS', _sat(15), 'Royal Park'),
      _match(
        'OJO',
        'RUF',
        _sat(15),
        'Ojobi Park',
        result: _score(2, 1, approved: true),
      ),
    ];
    final reminders = _Reminders();
    await _pump(
      tester,
      sunday,
      season: season,
      reminders: reminders,
      picture: 'sunday',
    );
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Late'), findsOneWidget);
    expect(find.text('The report was due at 5:00 pm'), findsOneWidget);
    expect(find.text('Reminded by the app at 5:00 pm'), findsOneWidget);
    expect(find.text('Report approved, 2–1'), findsOneWidget);
    await tester.tap(find.text('Remind'));
    await tester.pump();
    expect(reminders.sent, ['RSF-GUS person:ref']);
    await tester.pump(const Duration(seconds: 8));

    await _pump(tester, sunday, season: [season.last]);
    expect(find.text('Yesterday'), findsNothing);
  });

  testWidgets('Division and Juvenile together: pages, age groups inside', (
    tester,
  ) async {
    final both = [
      ..._saturday,
      _match('OJO', 'FET', _sat(13), 'Ojobi Park', group: AgeGroup.u13),
      _match('GUS', 'AST', _sat(16), 'Potsin Park', group: AgeGroup.u17),
    ];
    await _pump(
      tester,
      _sat(9),
      season: both,
      officials: {for (final f in _saturday) f.id: _crew(f)},
      sheets: {
        for (final f in _saturday) ...[(f.id, f.home.id), (f.id, f.away.id)],
      },
      picture: 'both',
    );
    expect(find.text('MATCH DAY · DIVISION AND JUVENILE'), findsOneWidget);
    await tester.tap(find.text('Juvenile'));
    await tester.pumpAndSettle();
    expect(find.text('OJO B v FET B'), findsOneWidget);
    expect(find.text('Appoint a referee'), findsOneWidget);
    expect(find.text('U15'), findsNothing);
    await tester.tap(find.text('U17'));
    await tester.pumpAndSettle();
    expect(find.text('GUS B v AST B'), findsOneWidget);
    await _picture(tester, 'both-juvenile');
  });

  // ---------- Search ----------

  testWidgets('search: players, teams and matches, by any name', (
    tester,
  ) async {
    final router = await _pump(
      tester,
      _normal,
      season: [..._season, _toReview],
      officials: {
        ..._officials(),
        _toReview.id: _crew(_toReview, referee: 'Kofi Nyarko'),
      },
    );
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    // Only the search, not the page under it
    expect(find.text('Needs you'), findsNothing);
    await tester.enterText(find.byType(TextField), 'kofi');
    await tester.pumpAndSettle();
    await _picture(tester, 'search');
    expect(find.text('Kofi Owusu', findRichText: true), findsOneWidget);
    expect(
      find.text('Manager: Kofi Mensah', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.text('Referee: Kofi Nyarko', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.text('BDU v GUS, Sat 26 Dec', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('Show all'), findsNothing);
    await tester.tap(find.text('Kofi Essel', findRichText: true));
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminJuvenileChild('p2'));
  });

  testWidgets('search: a screen by part of a word, any capitals; it opens', (
    tester,
  ) async {
    final router = await _pump(tester, _normal);
    Future<void> type(String words) async {
      await tester.enterText(find.byType(TextField), words);
      await tester.pumpAndSettle();
    }

    double y(String heading) => tester.getTopLeft(find.text(heading)).dy;

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await type('STA');
    // Screens, Players, Teams, Matches: the headings in this order
    expect(y('Screens'), lessThan(y('Teams')));
    expect(y('Teams'), lessThan(y('Matches')));
    await _picture(tester, 'search-screens');
    await type('ko');
    expect(find.text('Screens'), findsNothing);
    expect(find.text('Players'), findsOneWidget);
    await type('xyz');
    expect(find.textContaining('a match or a screen'), findsOneWidget);
    await type('son sta');
    await tester.tap(find.text('Season stats', findRichText: true));
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminStats);
  });

  testWidgets('a laptop: the box, Ctrl K, Esc', (tester) async {
    await _pump(
      tester,
      _normal,
      size: const Size(1280, 1500),
      officials: normalOfficials,
      season: [..._season, _oldLate, _toReview],
      picture: 'laptop',
    );
    expect(find.text('Ctrl K'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    // Both charts and the leaders side by side
    expect(
      _y(tester, 'Players by competition'),
      closeTo(_y(tester, 'Players by position'), 2),
    );
    expect(_y(tester, 'Needs you'), closeTo(_y(tester, 'Next matches'), 2));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'afr v pot');
    await tester.pumpAndSettle();
    expect(
      find.text('AFR v POT, Sat 2 Jan', findRichText: true),
      findsOneWidget,
    );
    // The page is still there under it
    expect(find.text('Needs you'), findsOneWidget);
    await _picture(tester, 'laptop-search');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
  });

  // ---------- Watch ----------

  testWidgets('watching live: never without "Live, not final"', (tester) async {
    await _pump(
      tester,
      _sat(13, 30),
      logs: {'AST-BDU': _log},
      at: Routes.adminTimeline('AST-BDU'),
      size: const Size(390, 900),
      picture: 'live',
    );
    expect(find.text('Match timeline'), findsOneWidget);
    expect(find.text('Live, not final'), findsOneWidget);
    expect(
      find.textContaining('N. Sam (4th official) writes this'),
      findsOneWidget,
    );
    expect(find.text("First half · 31' · Asebu Park"), findsOneWidget);
    expect(find.text('Review the report'), findsNothing);
  });

  testWidgets("the referee's report takes the live log's place", (
    tester,
  ) async {
    final sent = SentReport(
      report: MatchReport(
        fixtureId: 'AST-BDU',
        homeId: 'ast',
        awayId: 'bdu',
        events: const [_quansah, _donkor],
        addedTime: const {0: 2, 1: 4},
        squads: {
          for (final t in ['ast', 'bdu'])
            t: ReportSquad.fromSheet(_sheet('AST-BDU', t)),
        },
      ),
      status: ReportStatus.submitted,
      refereeName: 'Ebo Baidoo',
      signedAt: _sat(15, 15),
      sentAt: _sat(15, 20),
    );
    final router = await _pump(
      tester,
      _sat(15, 30),
      season: played(),
      reports: FakeReports()..server = sent,
      at: Routes.adminTimeline('AST-BDU'),
      size: const Size(390, 900),
      picture: 'sent',
    );
    expect(find.text("The referee's report, official"), findsOneWidget);
    expect(
      find.text('Sent by E. Baidoo at 3:20 pm. The live log is closed.'),
      findsOneWidget,
    );
    expect(find.text('Live, not final'), findsNothing);
    await tester.tap(find.text('Review the report'));
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminReportReview('AST-BDU'));
  });

  testWidgets('match reports: late, to review, to read', (tester) async {
    final router = await _pump(
      tester,
      _normal,
      season: [_oldLate, _toReview],
      officials: {_oldLate.id: _crew(_oldLate), _toReview.id: _crew(_toReview)},
      toReview: [(fixtureId: _toReview.id, sentAt: DateTime(2026, 12, 27, 10))],
      toRead: [_unread(_toReview.id, poor: true), _unread(_oldLate.id)],
      lateCommissioners: [
        ReportDuty.commissioner(_oldLate, _who('c1', 'Efua Quansah')),
        ReportDuty.commissioner(_toReview, _who('fa1', 'Isaac Otabil')),
      ],
      at: Routes.adminReports,
      size: const Size(390, 900),
      picture: 'reports-list',
    );
    expect(_y(tester, 'Late') < _y(tester, 'To review'), isTrue);
    expect(_y(tester, 'To review') < _y(tester, 'To read'), isTrue);
    expect(find.text('Kwame Addo, referee, 40 h late'), findsOneWidget);
    // 4d6: the commissioners' too, one's own without Call
    expect(find.text('Efua Quansah, commissioner, 40 h late'), findsOneWidget);
    expect(find.text('You, commissioner, 42 h late'), findsOneWidget);
    expect(find.byType(CallPersonButton), findsNWidgets(2));
    expect(find.text("Referee's report · 1–1 · sent Sunday"), findsOneWidget);
    expect(find.text("Commissioner's report · nothing poor"), findsOneWidget);
    await tester.tap(
      find.text(
        "Commissioner's report · AED (defibrillator): Not there, and 1 more",
      ),
    );
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminReportReview(_toReview.id));
    expect(router.state.uri.queryParameters['tab'], 'commissioner');
  });

  testWidgets("Home: a commissioner's report is late", (tester) async {
    FaWaiting only(List<ReportDuty> late_) => FaWaiting(
      newTeams: 0,
      teamChanges: 0,
      players: 0,
      screening: 0,
      payments: 0,
      correctionsBack: 0,
      lateCommissioners: late_,
    );
    final efua = ReportDuty.commissioner(_oldLate, _who('c1', 'Efua Quansah'));
    // The match day list never hides it
    expect(only([efua]).without({_oldLate.id}).total, 1);
    var router = await _pump(
      tester,
      _normal,
      season: [..._season, _oldLate, _toReview],
      waiting: only([efua]),
      picture: 'commissioner-late',
    );
    expect(find.text('NYE v AFR · Efua Quansah, 40 h late'), findsOneWidget);
    await tester.tap(find.text("1 commissioner's report is late"));
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminReportReview(_oldLate.id));
    expect(router.state.uri.queryParameters['tab'], 'commissioner');
    router = await _pump(
      tester,
      _normal,
      season: [..._season, _oldLate, _toReview],
      waiting: only([
        ReportDuty.commissioner(_toReview, _who('fa1', 'Isaac Otabil')),
        efua,
      ]),
    );
    expect(find.text('First: BDU v GUS · you, 42 h late'), findsOneWidget);
    await tester.tap(find.text("2 commissioner's reports are late"));
    await tester.pumpAndSettle();
    expect(find.text('Match reports'), findsWidgets);
  });

  testWidgets('a group photo is late (4d7): Home and Match reports', (
    tester,
  ) async {
    PhotoDuty photo(Fixture f, FixtureSide side, String commissioner) =>
        PhotoDuty.of(
          [
            GroupPhotoAsk(
              fixtureId: f.id,
              teamId: side.id,
              commissionerId: commissioner,
              commissionerName: 'Efua Quansah',
              players: const [
                AskedPlayer(id: 'p6', name: 'B. Otoo', number: 6),
              ],
            ),
          ],
          [f],
        ).single;
    FaWaiting only(List<PhotoDuty> late_) => FaWaiting(
      newTeams: 0,
      teamChanges: 0,
      players: 0,
      screening: 0,
      payments: 0,
      correctionsBack: 0,
      latePhotos: late_,
    );
    final one = photo(_oldLate, _oldLate.home, 'c1');
    final own = photo(_toReview, _toReview.away, 'fa1');
    // The match day list never hides it
    expect(only([one]).without({_oldLate.id}).total, 1);
    var router = await _pump(
      tester,
      _normal,
      season: [..._season, _oldLate, _toReview],
      waiting: only([one]),
      picture: 'photo-late',
    );
    expect(find.text('NYE v AFR · 6 B. Otoo (NYE), 40 h late'), findsOneWidget);
    await tester.tap(find.text('1 group photo is late'));
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminMatch(_oldLate.id));
    router = await _pump(
      tester,
      _normal,
      season: [_oldLate, _toReview],
      officials: {_oldLate.id: _crew(_oldLate), _toReview.id: _crew(_toReview)},
      latePhotos: [own, one],
      at: Routes.adminReports,
      size: const Size(390, 900),
      picture: 'reports-photos',
    );
    // Nobody calls themselves: the referee's and Efua's
    expect(find.byType(CallPersonButton), findsNWidgets(2));
    expect(
      find.text('Group photo of 6 B. Otoo (GUS), 42 h late'),
      findsOneWidget,
    );
    await tester.tap(find.text('Group photo of 6 B. Otoo (NYE), 40 h late'));
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminMatch(_oldLate.id));
  });

  testWidgets("Home: the commissioners' reports to read", (tester) async {
    FaWaiting only(List<UnreadReport> toRead) => FaWaiting(
      newTeams: 0,
      teamChanges: 0,
      players: 0,
      screening: 0,
      payments: 0,
      correctionsBack: 0,
      reportsToRead: toRead,
    );
    final one = [_unread(_toReview.id, poor: true)];
    // The match day list never hides them
    expect(only(one).without({_toReview.id}).total, 1);
    var router = await _pump(
      tester,
      _normal,
      season: [..._season, _oldLate, _toReview],
      waiting: only(one),
      picture: 'to-read',
    );
    expect(find.text('1 has something poor'), findsOneWidget);
    await tester.tap(find.text("Commissioner's reports to read"));
    await tester.pumpAndSettle();
    expect(_page(router), Routes.adminReportReview(_toReview.id));
    expect(router.state.uri.queryParameters['tab'], 'commissioner');
    router = await _pump(
      tester,
      _normal,
      season: [..._season, _oldLate, _toReview],
      waiting: only([_unread(_toReview.id), _unread(_oldLate.id)]),
    );
    expect(find.text('Nothing poor in them'), findsOneWidget);
    await tester.tap(find.text("Commissioner's reports to read"));
    await tester.pumpAndSettle();
    expect(find.text('To read'), findsNothing); // the list is empty here
    expect(find.text('Match reports'), findsWidgets);
  });

  // ---------- Every size ----------

  for (final (name, size, text) in const [
    ('320', Size(320, 3900), 1.0),
    ('375 large text', Size(375, 4800), 1.5),
    ('tablet', Size(700, 3000), 1.0),
    ('small laptop', Size(900, 3000), 1.3),
    ('laptop', Size(1280, 1500), 1.0),
  ]) {
    testWidgets('nothing overflows: $name', (tester) async {
      final file = name.replaceAll(' ', '-');
      await _pump(
        tester,
        _normal,
        size: size,
        text: text,
        look: Brightness.dark,
        officials: normalOfficials,
        season: [..._season, _oldLate, _toReview],
        picture: '$file-dark-normal',
      );
      await _pump(
        tester,
        _sat(13, 30),
        size: size,
        text: text,
        look: Brightness.dark,
        officials: _officials(cant: 'ill'),
        logs: {'AST-BDU': _log},
        picture: '$file-dark-matchday',
      );
    });
  }
}
