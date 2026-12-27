import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_stats.dart';
import 'package:gedfa_connect/features/match_reports/domain/player_season.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/players/data/player_profile_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/players/presentation/player_profile_screen.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "This season" on a player's profile (Isaac, 27 Dec 2026).

ReportSquad _squad(String team) => ReportSquad(
  players: [
    for (var i = 1; i <= 14; i++)
      ReportPlayer(
        id: '$team$i',
        name: '$team $i',
        number: i,
        starter: i <= 11,
        goalkeeper: i == 1,
      ),
  ],
);

MatchEvent _e(
  MatchEventType type,
  String player,
  int minute, {
  GoalKind goal = GoalKind.open,
  CardColour card = CardColour.yellow,
  String? assist,
  String? on,
}) => MatchEvent(
  id: 0,
  type: type,
  teamId: player.substring(0, 3),
  playerId: player,
  minute: minute,
  goal: goal,
  card: card,
  assistId: assist,
  onId: on,
);

/// As the profile gets it: the short copy everybody may read.
MatchReport _report(
  String id,
  List<MatchEvent> events, {
  ReportEnd end = const ReportEnd(),
}) => matchStatsFrom({
  ...matchStatsMap(
    MatchReport(
      fixtureId: id,
      homeId: 'OJO',
      awayId: 'RUF',
      squads: {'OJO': _squad('OJO'), 'RUF': _squad('RUF')},
      events: [for (final (i, e) in events.indexed) e.withId(i + 1)],
      end: end,
    ),
  ),
  'season': '2026-27',
})!;

final _reports = [
  _report('a', [
    _e(MatchEventType.goal, 'RUF9', 10),
    _e(MatchEventType.goal, 'RUF9', 20, goal: GoalKind.penalty),
    _e(MatchEventType.goal, 'RUF10', 30, assist: 'RUF9'),
    _e(MatchEventType.goal, 'RUF9', 40, goal: GoalKind.own),
    _e(MatchEventType.miss, 'RUF9', 50),
    // A goal of the other team
    _e(MatchEventType.goal, 'OJO9', 55),
    _e(MatchEventType.sub, 'RUF10', 60, on: 'RUF12'),
  ]),
  _report('b', [
    _e(MatchEventType.card, 'RUF9', 15),
    _e(MatchEventType.card, 'RUF9', 70),
    // On the bench, and booked there
    _e(MatchEventType.card, 'RUF13', 75, card: CardColour.red),
  ]),
  // Nobody came: no app for anybody
  _report('c', [], end: const ReportEnd(ending: MatchEnding.noShow)),
];

(int, int, int, int, int) _of(String id, [List<MatchReport>? reports]) {
  final s = PlayerSeason.of(id, reports ?? _reports);
  return (s.apps, s.goals, s.assists, s.yellow, s.red);
}

Future<void> _picture(WidgetTester tester, String name) async {
  final folder = Platform.environment['PLAYER_SEASON_OUT'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final image = await layer.toImage(
      Offset.zero & tester.view.physicalSize,
      pixelRatio: 2,
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$folder/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _pump(
  WidgetTester tester,
  Stream<List<MatchReport>> Function() reports, {
  Size size = const Size(390, 1200),
  Brightness look = Brightness.light,
  double text = 1,
  String player = 'RUF9',
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        matchStatsProvider.overrideWith((ref) => reports()),
        playerProvider.overrideWith(
          (ref, id) => Stream.value(
            Player(
              id: id,
              teamId: 'RUF',
              teamName: 'Royal Unique FC',
              category: Competition.division,
              fullName: 'Kwesi Mensah',
              dob: DateTime(2002),
              position: Position.st,
              jerseyNo: 9,
              status: ApprovalStatus.approved,
              playerCode: 'GE26-0009',
            ),
          ),
        ),
        teamProfilesProvider.overrideWith(
          (ref) => Stream.value(const <String, PlayerProfile>{}),
        ),
        armbandsProvider.overrideWith(
          (ref, category) => Stream.value(const Armbands()),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: look == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: PlayerProfileScreen(playerId: player),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _box(WidgetTester tester, String label) =>
    tester.widget<Text>(find.byKey(ValueKey('season-$label'))).data!;

void main() {
  test('goals, assists and cards; an own goal and a miss are no goal', () {
    // Two yellows in one match: one yellow, one red, as in Season stats
    expect(_of('RUF9'), (2, 2, 1, 1, 1));
  });

  test('an app is a start or coming on, never the bench', () {
    expect(_of('RUF10'), (2, 1, 0, 0, 0), reason: 'started, went off');
    expect(_of('RUF12'), (1, 0, 0, 0, 0), reason: 'came on once');
    expect(_of('RUF13'), (0, 0, 0, 0, 1), reason: 'sent off from the bench');
    expect(_of('RUF14'), (0, 0, 0, 0, 0));
    expect(_of('someone'), (0, 0, 0, 0, 0));
  });

  test('a walkover counts only once it was kicked off', () {
    MatchReport walkover(int minute) => _report(
      'w',
      [],
      end: ReportEnd(ending: MatchEnding.walkover, minute: minute),
    );
    expect(_of('RUF9', [walkover(0)]).$1, 0);
    expect(_of('RUF9', [walkover(30)]).$1, 1);
  });

  testWidgets('the profile shows the numbers', (tester) async {
    await _pump(tester, () => Stream.value(_reports));
    expect(
      [
        for (final l in ['Apps', 'Goals', 'Assists', 'Yellow', 'Red'])
          _box(tester, l),
      ],
      ['2', '2', '1', '1', '1'],
    );
    expect(
      find.text('League and cups, from approved match reports.'),
      findsOneWidget,
    );
    expect(find.textContaining('Phase'), findsNothing);
    await _picture(tester, 'profile');
  });

  testWidgets('before the first report: zeros and why', (tester) async {
    await _pump(tester, () => Stream.value(const []));
    expect(_box(tester, 'Apps'), '0');
    expect(find.textContaining('Nothing yet'), findsOneWidget);
  });

  testWidgets('an error never shows zeros; Try again reads again', (
    tester,
  ) async {
    var tries = 0;
    await _pump(
      tester,
      () => ++tries == 1 ? Stream.error('refused') : Stream.value(_reports),
    );
    expect(find.text("Couldn't load this season"), findsOneWidget);
    expect(find.text('Apps'), findsNothing);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(_box(tester, 'Goals'), '2');
  });

  testWidgets('fits a small phone with large text, dark', (tester) async {
    await _pump(
      tester,
      () => Stream.value(_reports),
      size: const Size(320, 1500),
      look: Brightness.dark,
      text: 1.3,
    );
    expect(tester.takeException(), isNull);
    await _picture(tester, 'profile-320-dark');
  });
}
