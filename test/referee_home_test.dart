// HT2: the referee's Home in every state (mockup ht-home-screens.html,
// Referee), and the clubs' news when an official changes.
// To look at the screens: REFEREE_HOME_OUT=folder flutter test this file
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/widgets/spotlight.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/notifications/domain/announcement.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/domain/referee_home.dart';
import 'package:gedfa_connect/features/officials/presentation/referee_home_screen.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/match_day_board.dart';
import 'package:gedfa_connect/features/officials/presentation/widgets/referee_kits.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_live_logs.dart';
import 'fake_match_reports.dart';

class _FakeOfficials implements OfficialsRepository {
  final asked = <String>[];

  @override
  Future<void> cantMakeIt(
    Fixture f, {
    required OfficialPlace place,
    required AppointedOfficial me,
    required String reason,
  }) async => asked.add('${f.id} ${place.name} ${me.uid}: $reason');

  @override
  Future<void> canComeAfterAll(
    Fixture f, {
    required OfficialPlace place,
    required AppointedOfficial me,
  }) async => asked.add('${f.id} ${place.name} ${me.uid} comes');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

KitChoice _kit(KitSlot slot, Color c) => KitChoice(
  slot: slot,
  kit: Kit(primary: c, shorts: Colors.white, socks: c),
  raw: const {},
);

const _names = {
  'OJO': 'Ojobi Rangers FC',
  'RUF': 'Royal Unique FC',
  'AST': 'Asebu Stars',
  'GUS': 'Gomoa United',
};

Fixture _match(
  String id,
  String home,
  String away,
  DateTime? at,
  String venue, {
  int round = 8,
  MatchResult? result,
}) => Fixture(
  id: id,
  season: '2026-27',
  competitionId: '2026-27_division-league',
  category: Competition.division,
  round: round,
  home: FixtureSide(
    id: home.toLowerCase(),
    name: _names[home]!,
    shortName: home,
    colour: const Color(0xFFB3122A),
  ),
  away: FixtureSide(
    id: away.toLowerCase(),
    name: _names[away]!,
    shortName: away,
    colour: const Color(0xFF1E88E5),
  ),
  kits: MatchKits(
    home: _kit(KitSlot.home, const Color(0xFFB3122A)),
    away: _kit(KitSlot.away, const Color(0xFF1E88E5)),
    homeGk: _kit(KitSlot.goalkeeper, const Color(0xFF7B1FA2)),
    awayGk: _kit(KitSlot.goalkeeper, const Color(0xFFFF9800)),
  ),
  kickoffAt: at,
  venue: venue,
  status: at == null ? FixtureStatus.postponed : FixtureStatus.scheduled,
  result: result,
);

final _kickoff = DateTime(2027, 1, 2, 15);
final _next = _match('m8', 'OJO', 'RUF', _kickoff, 'Ojobi Park');
final _later = [
  _match('m9', 'AST', 'GUS', DateTime(2027, 1, 9, 13), 'Asebu Park'),
  _match('u1', 'RUF', 'AST', DateTime(2027, 1, 6, 15, 30), 'Royal Park'),
];
final _old = [
  for (var i = 1; i <= 3; i++)
    _match('o$i', 'GUS', 'AST', DateTime(2026, 11, i, 15), 'Potsin Park'),
];

const _me = AppointedOfficial(uid: 'r1', name: 'Kwame Addo');
const _crew = {
  OfficialPlace.referee: _me,
  OfficialPlace.assistant1: AppointedOfficial(uid: 'r2', name: 'Esi Owusu'),
  OfficialPlace.assistant2: AppointedOfficial(uid: 'r3', name: 'Paul Quaye'),
  OfficialPlace.fourth: AppointedOfficial(uid: 'r4', name: 'Nana Boateng'),
  OfficialPlace.commissioner: AppointedOfficial(
    uid: 'f1',
    name: 'Kwesi Arthur',
  ),
};

MatchOfficials _with(
  String id,
  Map<OfficialPlace, AppointedOfficial> places, {
  String? cant,
  DateTime? at,
}) => MatchOfficials(
  fixtureId: id,
  places: places,
  cantMake: {'r1': ?cant},
  cantMakeAt: {'r1': ?at},
);

final _mine = {
  'm8': _with('m8', _crew),
  'm9': _with('m9', const {OfficialPlace.assistant1: _me}),
  'u1': _with('u1', const {OfficialPlace.referee: _me}),
  'o1': _with('o1', const {OfficialPlace.referee: _me}),
  'o2': _with('o2', const {OfficialPlace.referee: _me}),
  'o3': _with('o3', const {OfficialPlace.fourth: _me}),
};

/// The crew with me in [place].
Map<String, MatchOfficials> _as(OfficialPlace place) => {
  ..._mine,
  'm8': _with('m8', {
    ..._crew,
    OfficialPlace.referee: const AppointedOfficial(
      uid: 'r9',
      name: 'Yaw Darko',
    ),
    place: _me,
  }),
};

TeamSheet _sheet(String team) => TeamSheet(
  fixtureId: 'm8',
  teamId: team,
  category: Competition.division,
  starters: [for (var i = 1; i <= 11; i++) '$team$i'],
  bench: [for (var i = 12; i <= 18; i++) '$team$i'],
  numbers: {for (var i = 1; i <= 18; i++) '$team$i': i},
);

final _goal = LiveLog(
  events: const {
    1: MatchEvent(
      id: 1,
      type: MatchEventType.goal,
      teamId: 'ojo',
      playerId: 'ojo9',
      minute: 14,
    ),
  },
  byName: 'Nana Boateng',
);

const _pinned = Announcement(
  id: 'a1',
  title: 'Referees meeting',
  body: 'Saturday at 9:00 am, GEDFA office.',
  to: Audience.referees,
  important: false,
  pinned: true,
  createdBy: 'fa1',
  createdByName: 'GEDFA',
);

const _phone = Size(390, 1900);

/// Home at [now], with the places it can open as small pages.
Future<GoRouter> _pump(
  WidgetTester tester,
  DateTime now, {
  Size size = _phone,
  Brightness look = Brightness.light,
  Map<String, MatchOfficials>? mine,
  List<Fixture>? season,
  LiveLog? log,
  FakeReports? reports,
  _FakeOfficials? desk,
  bool sheets = true,
  Announcement? pinned = _pinned,
  List<UnreadReport> commissionerBack = const [],
  bool commissionerOn = false,
  CommissionerReport? draft,
  String? picture,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    if (draft != null)
      CommissionerDraftNotifier.keyFor('r1', 'm8'): jsonEncode(draft.toMap()),
  });
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: '/referee/home',
    routes: [
      GoRoute(
        path: '/referee/home',
        builder: (_, _) => RefereeHomeScreen(now: now),
      ),
      GoRoute(
        path: '/:a/:b',
        builder: (_, state) => Text('page ${state.uri}'),
        routes: [
          GoRoute(
            path: ':c/:d',
            builder: (_, state) => Text('page ${state.uri}'),
            routes: [
              GoRoute(
                path: ':e',
                builder: (_, state) => Text('page ${state.uri}'),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
        sharedPreferencesProvider.overrideWithValue(prefs),
        liveLogRepositoryProvider.overrideWithValue(FakeLiveLogs(log)),
        matchReportRepositoryProvider.overrideWithValue(
          reports ?? FakeReports(),
        ),
        myCommissionerReportsProvider.overrideWith(
          (ref) => Stream.value(commissionerBack),
        ),
        officialsRepositoryProvider.overrideWithValue(desk ?? _FakeOfficials()),
        isOnlineProvider.overrideWith((ref) => Stream.value(true)),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            const AppUser(
              uid: 'r1',
              role: UserRole.referee,
              displayName: 'Kwame Addo',
            ),
          ),
        ),
        currentUserProvider.overrideWith((ref) => Stream.value(null)),
        leagueSettingsProvider.overrideWith(
          (ref) => Stream.value(
            LeagueSettings(
              commissionerSpells: {
                if (commissionerOn)
                  Competition.division: ReportSpell(from: DateTime(2026, 12)),
              },
            ),
          ),
        ),
        seasonFixturesProvider.overrideWith(
          (ref) => Stream.value(season ?? [..._later, _next, ..._old]),
        ),
        minuteProvider.overrideWithValue(now),
        myAppointmentsProvider.overrideWith(
          (ref) => Stream.value(mine ?? _mine),
        ),
        unreadCountProvider.overrideWithValue(1),
        teamSheetProvider.overrideWith(
          (ref, key) =>
              Stream.value(sheets || key.$2 == 'ojo' ? _sheet(key.$2) : null),
        ),
        myNotificationsProvider.overrideWith((ref) => Stream.value([])),
        readMarkProvider.overrideWith((ref) => Stream.value(const ReadMark())),
        pinnedAnnouncementProvider.overrideWithValue(pinned),
        myAudienceProvider.overrideWithValue('person:r1'),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: look == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
        routerConfig: router,
        builder: (_, child) =>
            RepaintBoundary(key: const ValueKey('picture'), child: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);

  final out = Platform.environment['REFEREE_HOME_OUT'];
  if (out != null && picture != null) {
    final box = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('picture')),
    );
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 1.5);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$picture.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }
  return router;
}

double _y(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

final _tuesday = DateTime(2026, 12, 29, 8);
final _onePm = DateTime(2027, 1, 2, 13);

void main() {
  group('what Home says (pure)', () {
    test('where the match stands, minute by minute', () {
      MatchStage at(int h, int m) =>
          MatchStage.of(_next, DateTime(2027, 1, 2, h, m));
      expect(MatchStage.of(_next, DateTime(2027, 1, 1, 23)), MatchStage.ahead);
      expect(at(0, 5), MatchStage.today);
      expect(at(14, 0), MatchStage.today);
      expect(at(14, 1), MatchStage.sheetsOpen);
      expect(at(14, 59), MatchStage.sheetsOpen);
      expect(at(15, 0), MatchStage.playing);
      final postponed = _match('p', 'OJO', 'RUF', null, 'Ojobi Park');
      expect(MatchStage.of(postponed, _onePm), MatchStage.ahead);
    });

    test("Can't make it: any day, match day too, until kick-off", () {
      expect(maySayCantMakeIt(_next, _tuesday), isTrue);
      expect(maySayCantMakeIt(_next, DateTime(2027, 1, 2, 14, 59)), isTrue);
      expect(maySayCantMakeIt(_next, _kickoff), isFalse);
      final postponed = _match('p', 'OJO', 'RUF', null, 'Ojobi Park');
      expect(maySayCantMakeIt(postponed, _tuesday), isTrue);
    });

    test('the time left, a started minute counted', () {
      expect(timeLeft(_kickoff, _onePm), (hours: 2, minutes: 0));
      expect(timeLeft(_kickoff, DateTime(2027, 1, 2, 13, 0, 30)), (
        hours: 2,
        minutes: 0,
      ));
      expect(timeLeft(_kickoff, DateTime(2027, 1, 2, 16)), (
        hours: 0,
        minutes: 0,
      ));
    });

    test('the steps of match day, for the referee and for others', () {
      final a = (
        match: _next,
        place: OfficialPlace.referee,
        officials: _mine['m8']!,
      );
      expect(matchDaySteps(a, 'r1', _onePm), [
        (
          when: 'Now',
          title: 'Go to Ojobi Park',
          detail: 'You and 4 others are on this match',
        ),
        (
          when: '2:00 pm',
          title: 'Both team sheets open to you',
          detail: 'In 1 hour, with player IDs. K. Arthur checks the players',
        ),
        (
          when: '3:00 pm',
          title: 'Kick-off',
          detail: 'N. Boateng keeps the live log',
        ),
        (
          when: 'After',
          title: 'Your match report',
          detail: 'Send it by Sun 3 Jan, 5:00 pm',
        ),
      ]);
      final fourth = (
        match: _next,
        place: OfficialPlace.fourth,
        officials: _as(OfficialPlace.fourth)['m8']!,
      );
      final steps = matchDaySteps(fourth, 'r1', _onePm);
      expect(steps[2].detail, 'You keep the live log');
      expect(steps[3].title, 'The match report');
      expect(steps[3].detail, 'Y. Darko sends the match report');
      // A referee alone does it all (4d8)
      final alone = matchDaySteps(
        (
          match: _next,
          place: OfficialPlace.referee,
          officials: MatchOfficials(
            fixtureId: 'm8',
            places: {
              OfficialPlace.referee: _mine['m8']![OfficialPlace.referee]!,
            },
          ),
        ),
        'r1',
        _onePm,
      );
      expect(
        alone[1].detail,
        'In 1 hour, with player IDs. You check the players',
      );
      expect(alone[2].detail, 'You keep the live log');
    });

    test('my season: the numbers add up', () {
      final list = appointmentsOf('r1', _mine, _old, _tuesday);
      final s = RefereeSeason.of(list.played);
      expect((s.done, s.asReferee, s.other), (3, 2, 1));
      expect(s.otherWords, 'as assistant or 4th');
    });

    test('the newest entry of the live log', () {
      expect(
        lastLogged(_goal, _next, (_, _) => 9),
        "N. Boateng logged a goal, OJO 9, 14'",
      );
      expect(
        lastLogged(_goal, _next, (_, _) => null),
        "N. Boateng logged a goal, OJO, 14'",
      );
      const missed = LiveLog(
        events: {
          1: MatchEvent(
            id: 1,
            type: MatchEventType.miss,
            teamId: 'ojo',
            playerId: 'ojo9',
            minute: 20,
          ),
        },
        byName: 'Nana Boateng',
      );
      expect(
        lastLogged(missed, _next, (_, _) => 9),
        "N. Boateng logged a missed penalty, OJO 9, 20'",
      );
      expect(lastLogged(const LiveLog(), _next, (_, _) => 1), isNull);
    });
  });

  group("the clubs' news when an official changes", () {
    final before = _mine['m8']!;
    final after = before.withPlace(
      OfficialPlace.assistant2,
      const AppointedOfficial(uid: 'r7', name: 'John Mensah'),
    );

    test('from 24 hours before, with the name', () {
      final news = before.newsForClubs(_next, after, DateTime(2027, 1, 1, 16));
      expect(news, hasLength(1));
      expect(
        news.single,
        startsWith('Assistant 2 for OJO v RUF is now J. Mensah'),
      );
      final off = before.newsForClubs(
        _next,
        before.withPlace(OfficialPlace.fourth, null),
        _onePm,
      );
      expect(
        off.single,
        startsWith('4th official for OJO v RUF was taken off'),
      );
    });

    test('silent before that, and when nothing changed', () {
      expect(
        before.newsForClubs(_next, after, DateTime(2027, 1, 1, 14)),
        isEmpty,
      );
      expect(before.newsForClubs(_next, before, _onePm), isEmpty);
    });

    test('the note itself: the change, then the match', () {
      final line = before
          .newsForClubs(_next, after, DateTime(2027, 1, 1, 16))
          .single;
      final note = AppNotification(
        id: 'n1',
        audience: 'team',
        kind: NotificationKind.officialsChanged,
        teamId: 'ruf',
        teamName: 'Royal Unique FC',
        names: [line],
        count: 1,
        targetId: 'm8',
      );
      expect(note.title, 'Assistant 2 for OJO v RUF is now J. Mensah');
      expect(note.body, contains('Ojobi Park'));
    });

    test('when they said so is kept, and goes with them', () {
      final said = DateTime(2027, 1, 2, 13, 20);
      final o = _with('m8', _crew, cant: 'Bus broke down', at: said);
      final back = MatchOfficials.fromMap(
        'm8',
        o.toMap(season: '2026-27', by: 'fa1'),
      );
      expect(back.cantMakeAt, {'r1': said});
      expect(back.withPlace(OfficialPlace.referee, null).cantMakeAt, isEmpty);
    });
  });

  group('another day', () {
    for (final look in Brightness.values) {
      for (final size in const [
        Size(320, 2100),
        Size(390, 1500),
        Size(1366, 900),
      ]) {
        testWidgets('${size.width}, ${look.name}', (tester) async {
          await _pump(
            tester,
            _tuesday,
            size: size,
            look: look,
            picture: 'normal-${size.width.toInt()}-${look.name}',
          );
          expect(find.text('GEDFA CONNECT · REFEREE'), findsOneWidget);
          expect(
            find.text('Tue 29 Dec · 3 appointments coming up'),
            findsOneWidget,
          );
          expect(find.text('in 4 days'), findsOneWidget);
          // Big kits, mine in the middle
          expect(find.byType(SmallTeamKit), findsNWidgets(2));
          expect(find.byType(RefereeKit), findsNWidgets(2));
          expect(
            tester.widget<RefereeKit>(find.byType(RefereeKit).first).width,
            42,
          );
          expect(find.textContaining('You: black or'), findsOneWidget);
          // The four others
          for (final n in ['E. Owusu', 'P. Quaye', 'N. Boateng', 'K. Arthur']) {
            expect(find.text(n), findsOneWidget);
          }
          // Coming up, soonest first
          expect(_y(tester, 'RUF v AST'), lessThan(_y(tester, 'AST v GUS')));
          expect(find.text('matches done'), findsOneWidget);
          expect(find.text('Referees meeting'), findsOneWidget);
          expect(find.textContaining('caught up'), findsNothing);
          expect(find.byType(MatchDayBoard), findsNothing);
          if (size.width > 1000) {
            // Side by side
            expect(
              _y(tester, 'Coming up'),
              closeTo(_y(tester, 'Next appointment'), 2),
            );
          }
        });
      }
    }

    testWidgets('the buttons go to the right places', (tester) async {
      Future<void> open(String text, String page) async {
        await _pump(tester, _tuesday);
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
        expect(find.textContaining('page $page'), findsOneWidget);
      }

      await open('Match details', '/referee/matches/match/m8');
      await open('AST v GUS', '/referee/matches/match/m9');
      await open('matches done', '/referee/matches?list=played');
      await open('All matches ›', '/referee/matches');
    });

    testWidgets("Can't make it asks why and tells the FA", (tester) async {
      final desk = _FakeOfficials();
      await _pump(tester, _tuesday, desk: desk);
      await tester.tap(find.text("Can't make it"));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'I am travelling');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tell the FA'));
      await tester.pumpAndSettle();
      expect(desk.asked, ['m8 referee r1: I am travelling']);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });

    testWidgets('no appointment, no announcement', (tester) async {
      await _pump(tester, _tuesday, mine: const {}, pinned: null);
      expect(find.text('Next appointment'), findsOneWidget);
      expect(find.text('Coming up'), findsNothing);
      expect(find.text('From GEDFA'), findsNothing);
      expect(find.textContaining('no appointments yet'), findsOneWidget);
    });

    testWidgets("a commissioner sees the referee's kit as the referee's", (
      tester,
    ) async {
      await _pump(tester, _tuesday, mine: _as(OfficialPlace.commissioner));
      expect(find.textContaining('Referee: black or'), findsOneWidget);
    });
  });

  group('match day', () {
    for (final look in Brightness.values) {
      for (final size in const [
        Size(320, 1700),
        Size(390, 1500),
        Size(1366, 900),
      ]) {
        testWidgets('before the sheets, ${size.width}, ${look.name}', (
          tester,
        ) async {
          await _pump(
            tester,
            _onePm,
            size: size,
            look: look,
            picture: 'day-${size.width.toInt()}-${look.name}',
          );
          expect(
            find.text('MATCH DAY · DIVISION · MATCHDAY 8'),
            findsOneWidget,
          );
          expect(find.text('You are the referee today'), findsOneWidget);
          expect(
            [
              for (final d in tester.widgetList<FlapDigit>(
                find.byType(FlapDigit),
              ))
                d.digit,
            ].join(),
            '0200',
          );
          expect(
            find.text('to kick-off · 3:00 pm · Ojobi Park'),
            findsOneWidget,
          );
          expect(find.text('Go to Ojobi Park'), findsOneWidget);
          expect(find.text('Pack this'), findsOneWidget);
          expect(find.text("Can't make it"), findsOneWidget);
          expect(find.text('2 more appointments'), findsOneWidget);
          expect(
            find.text('Next: RUF v AST, Wed 6 Jan, 3:30 pm'),
            findsOneWidget,
          );
          expect(find.text('My season'), findsNothing);
        });
      }
    }

    testWidgets("can't make it: said, and taken back", (tester) async {
      final desk = _FakeOfficials();
      final mine = {
        ..._mine,
        'm8': _with(
          'm8',
          _crew,
          cant: 'Bus broke down',
          at: DateTime(2027, 1, 2, 13, 20),
        ),
      };
      await _pump(
        tester,
        DateTime(2027, 1, 2, 13, 30),
        mine: mine,
        desk: desk,
        picture: 'cant',
      );
      expect(find.byType(MatchDayBoard), findsNothing);
      expect(find.text("You said you can't make it"), findsOneWidget);
      expect(
        find.text(
          '1:20 pm · “Bus broke down”. The FA knows and is finding somebody '
          'else',
        ),
        findsOneWidget,
      );
      expect(find.text("Can't make it"), findsNothing);
      await tester.tap(find.text('I can come after all'));
      await tester.pumpAndSettle();
      expect(desk.asked, ['m8 referee r1 comes']);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      // From kick-off it can't be taken back
      await _pump(tester, DateTime(2027, 1, 2, 15, 5), mine: mine);
      expect(find.text('I can come after all'), findsNothing);
    });

    testWidgets('the sheets are open: the button opens at them', (
      tester,
    ) async {
      await _pump(tester, DateTime(2027, 1, 2, 14, 10), picture: 'sheets');
      expect(find.text('Both team sheets are open'), findsOneWidget);
      expect(find.text('OJO 18 players · RUF 18 players'), findsOneWidget);
      expect(find.text('0:50'), findsOneWidget);
      await tester.tap(find.text('See the team sheets'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('page /referee/matches/match/m8?at=sheets'),
        findsOneWidget,
      );
    });

    testWidgets('a club without a sheet is said plainly', (tester) async {
      await _pump(tester, DateTime(2027, 1, 2, 14, 10), sheets: false);
      expect(find.text('Both team sheets are open'), findsNothing);
      expect(find.text('OJO 18 players · RUF has no sheet'), findsOneWidget);
    });

    testWidgets('playing: the referee and the live log', (tester) async {
      await _pump(
        tester,
        DateTime(2027, 1, 2, 15, 20),
        log: _goal,
        picture: 'playing',
      );
      expect(find.text('The live log is on'), findsOneWidget);
      expect(find.text('1–0'), findsOneWidget);
      expect(find.textContaining(' min'), findsWidgets);
      expect(find.text("N. Boateng logged a goal, OJO 9, 14'"), findsOneWidget);
      await tester.tap(find.text('Open the timeline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('page /referee/matches/m'), findsOneWidget);
    });

    testWidgets('playing: the 4th official, and an assistant', (tester) async {
      final time = DateTime(2027, 1, 2, 15, 20);
      await _pump(tester, time, mine: _as(OfficialPlace.fourth));
      expect(find.text('You keep the live log'), findsOneWidget);
      expect(find.text('Open the live log'), findsOneWidget);
      // An assistant may not read the log, so no score is made up
      await _pump(
        tester,
        time,
        log: _goal,
        mine: _as(OfficialPlace.assistant1),
      );
      expect(find.text('The match is on'), findsOneWidget);
      expect(find.text('1–0'), findsNothing);
      expect(find.text('Match details'), findsOneWidget);
    });
  });

  group('after the match', () {
    testWidgets('the report to write, then late', (tester) async {
      await _pump(
        tester,
        DateTime(2027, 1, 2, 18),
        log: _goal,
        picture: 'report',
      );
      expect(find.text('Match report to write'), findsOneWidget);
      expect(find.text('Send it by Sun 5:00 pm · 23 h left'), findsOneWidget);
      expect(find.text('Write the report'), findsOneWidget);
      expect(_y(tester, 'Needs you'), lessThan(_y(tester, 'Next appointment')));
      await _pump(tester, DateTime(2027, 1, 3, 19), picture: 'late');
      expect(find.text('Your match report is late'), findsOneWidget);
    });

    testWidgets("the commissioner's report: to write, 3 h left, late", (
      tester,
    ) async {
      const mine = {
        'm8': MatchOfficials(
          fixtureId: 'm8',
          places: {
            OfficialPlace.commissioner: AppointedOfficial(
              uid: 'r1',
              name: 'Kwame Addo',
            ),
          },
        ),
      };
      Future<void> at(DateTime now, {String? picture, bool on = true}) => _pump(
        tester,
        now,
        mine: mine,
        commissionerOn: on,
        draft: now.day == 2 ? null : const CommissionerReport(),
        picture: picture,
      );
      final evening = DateTime(2027, 1, 2, 20);
      await at(evening, picture: 'commissioner-to-write');
      expect(find.text("Commissioner's report to write"), findsOneWidget);
      expect(find.text('Send it by Sun 5:00 pm · 21 h left'), findsOneWidget);
      expect(find.text('Write the report'), findsOneWidget);
      expect(find.text('Match report to write'), findsNothing);
      await at(DateTime(2027, 1, 3, 14));
      expect(find.text('Send it by Sun 5:00 pm · 3 h left'), findsOneWidget);
      await at(DateTime(2027, 1, 3, 19), picture: 'commissioner-late');
      expect(find.text("Your commissioner's report is late"), findsOneWidget);
      await tester.ensureVisible(find.text('Continue the report'));
      await tester.tap(find.text('Continue the report'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('page ${Routes.refereeCommissionerReport('m8')}'),
        findsOneWidget,
      );
      // Switched off: nothing to write
      await at(evening, on: false);
      expect(find.text("Commissioner's report to write"), findsNothing);
    });

    testWidgets('sent, then sent back with the reason', (tester) async {
      final played = _match(
        'm8',
        'OJO',
        'RUF',
        _kickoff,
        'Ojobi Park',
        result: const MatchResult(score: (home: 2, away: 1)),
      );
      SentReport report(ReportStatus status, [String? why]) => SentReport(
        report: const MatchReport(
          fixtureId: 'm8',
          homeId: 'ojo',
          awayId: 'ruf',
        ),
        status: status,
        refereeName: 'Kwame Addo',
        signedAt: DateTime(2027, 1, 2, 19, 5),
        sentAt: DateTime(2027, 1, 2, 19, 5),
        returnReason: why,
      );
      final now = DateTime(2027, 1, 2, 20);
      await _pump(
        tester,
        now,
        season: [..._later, played, ..._old],
        reports: FakeReports(report(ReportStatus.submitted)),
        picture: 'sent',
      );
      expect(find.text('Sent. The FA is checking it'), findsOneWidget);
      expect(find.text('sent 7:05 pm'), findsOneWidget);
      expect(find.text('Needs you'), findsNothing);
      await _pump(
        tester,
        now,
        season: [..._later, played, ..._old],
        reports: FakeReports(
          report(ReportStatus.returned, 'Who got the red card?'),
        ),
        picture: 'returned',
      );
      expect(find.text('Your match report came back'), findsOneWidget);
      expect(find.text('“Who got the red card?”'), findsOneWidget);
      expect(find.text('Correct the report'), findsOneWidget);
      expect(find.text('Sent. The FA is checking it'), findsNothing);
      // The commissioner's came back (4d5): its own words and its own page
      await _pump(
        tester,
        now,
        season: [..._later, played, ..._old],
        commissionerBack: [
          (
            fixtureId: played.id,
            sent: SentCommissionerReport(
              report: const CommissionerReport(),
              status: CommissionerStatus.returned,
              writerName: 'Kwame Addo',
              writerId: 'r1',
              signedAt: DateTime(2027, 1, 2, 19),
              returnReason: 'Which goal has the hole?',
            ),
          ),
        ],
      );
      expect(find.text("Your commissioner's report came back"), findsOneWidget);
      expect(find.text('“Which goal has the hole?”'), findsOneWidget);
      await tester.ensureVisible(find.text('Correct the report'));
      await tester.tap(find.text('Correct the report'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'page ${Routes.refereeCommissionerReport(played.id)}',
        ),
        findsOneWidget,
      );
    });
  });

  for (final calm in [false, true]) {
    testWidgets('a tap opens the exact place (less motion: $calm)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: calm),
            child: const Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    SizedBox(height: 2000),
                    Spotlight(
                      on: true,
                      child: SizedBox(height: 80, child: Text('here')),
                    ),
                    SizedBox(height: 2000),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.getTopLeft(find.text('here')).dy, greaterThan(600));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getTopLeft(find.text('here')).dy, inInclusiveRange(0, 300));
      Color ring() {
        final box = tester.widget<Container>(
          find.byKey(const ValueKey('spotlight')),
        );
        return ((box.foregroundDecoration! as BoxDecoration).border! as Border)
            .top
            .color;
      }

      expect(ring().a, greaterThan(0.4));
      await tester.pumpAndSettle();
      expect(ring().a, 0);
    });
  }
}
