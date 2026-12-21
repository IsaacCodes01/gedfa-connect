import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/core/utils/team_name_key.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fa/presentation/fa_requests_screen.dart';
import 'package:gedfa_connect/features/notifications/data/notifications_repository.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/teams/data/correction_request_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/suspension.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// MT-b (mockup MT2): the FA's Teams tab in the new look.

const _kit = Kit(
  primary: Colors.blue,
  shorts: Colors.white,
  socks: Colors.blue,
);

TeamRequest _request(
  String name,
  String short,
  String town,
  ApprovalStatus status, {
  Set<Competition> categories = const {Competition.division},
  int daysAgo = 0,
  String? reason,
}) => TeamRequest(
  uid: 'req-$short',
  teamName: name,
  shortName: short,
  town: town,
  homeGround: '$town Park',
  homeKit: _kit,
  awayKit: _kit,
  goalkeeperKit: _kit,
  officials: const [],
  status: status,
  categories: categories,
  rejectionReason: reason,
  createdAt: DateTime.now().subtract(Duration(days: daysAgo)),
);

final _requests = [
  _request('Asebu Stars', 'AST', 'Asebu', ApprovalStatus.pending, daysAgo: 3),
  _request(
    'Mumford Eagles',
    'MUE',
    'Mumford',
    ApprovalStatus.pending,
    categories: {Competition.division, Competition.juvenile},
  ),
  _request(
    'Gomoa Fetteh Youth',
    'GFY',
    'Fetteh',
    ApprovalStatus.rejected,
    categories: {Competition.juvenile},
    reason: 'Logo is blurred: send a clearer picture.',
  ),
  _request('Royal Unique FC', 'RUF', 'Ojobi', ApprovalStatus.approved),
  _request('Apam Youth', 'APY', 'Apam', ApprovalStatus.approved),
];

Team _team(String name, String short, String town, {bool suspended = false}) =>
    Team(
      id: teamNameKey(name),
      name: name,
      shortName: short,
      town: town,
      categories: const {Competition.division},
      adminUids: const ['u'],
      requestUid: 'req-$short',
      suspension: suspended
          ? const Suspension(id: 's1', reason: 'Unpaid fees')
          : null,
    );

final _teams = [
  _team('Royal Unique FC', 'RUF', 'Ojobi'),
  _team('Apam Youth', 'APY', 'Apam', suspended: true),
];

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(360, 740),
  Brightness brightness = Brightness.light,
  List<TeamRequest>? requests,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final router = GoRouter(
    initialLocation: Routes.admin,
    routes: [
      GoRoute(path: Routes.admin, builder: (_, _) => const FaRequestsScreen()),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) =>
              Stream.value(const AppUser(uid: 'me', role: UserRole.faAdmin)),
        ),
        unreadCountProvider.overrideWithValue(0),
        allTeamRequestsProvider.overrideWith(
          (ref) => Stream.value(requests ?? _requests),
        ),
        allTeamsProvider.overrideWith((ref) => Stream.value(_teams)),
        allTeamChangesProvider.overrideWith((ref) => Stream.value(const [])),
        allCorrectionRequestsProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
      ],
      child: MaterialApp.router(
        theme: brightness == Brightness.light
            ? AppTheme.light()
            : AppTheme.dark(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final brightness in Brightness.values) {
    for (final size in const [Size(360, 740), Size(1280, 800)]) {
      testWidgets('fits at ${size.width.toInt()} px, ${brightness.name}', (
        tester,
      ) async {
        await _pump(tester, size: size, brightness: brightness);
        expect(tester.takeException(), isNull);
        // The summary card and the pill switch
        expect(
          find.textContaining('2 teams', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('new teams'), findsOneWidget);
        expect(find.text('suspended'), findsOneWidget);
        expect(find.text('New teams'), findsOneWidget);
        expect(find.text('Changes'), findsOneWidget);
      });
    }
  }

  testWidgets('pending cards: gold edge, "Waiting 3 days" / "New today"', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Asebu Stars'), findsOneWidget);
    expect(find.text('Waiting 3 days'), findsOneWidget);
    expect(find.text('New today'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardEdge-waiting')), findsNWidgets(2));
    expect(find.text('Juvenile'), findsOneWidget);
  });

  testWidgets('Approved: green edge, red for a suspended team', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Approved'));
    await tester.pump();
    expect(find.text('In the league'), findsOneWidget);
    expect(find.text('Suspended'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardEdge-done')), findsOneWidget);
    expect(find.byKey(const ValueKey('cardEdge-bad')), findsOneWidget);
  });

  testWidgets('"suspended ›" opens the Approved list', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('suspended'));
    await tester.pump();
    expect(find.text('Apam Youth'), findsOneWidget);
    expect(find.text('Asebu Stars'), findsNothing);
  });

  testWidgets('Rejected: red edge and the reason', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Rejected'));
    await tester.pump();
    expect(find.text('Logo is blurred: send a clearer picture.'), findsOne);
    expect(find.byKey(const ValueKey('cardEdge-bad')), findsOneWidget);
  });

  testWidgets('search: the magnifier floats a box; it filters as you type', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(FloatingSearchBox), findsNothing);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingSearchBox), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('floatingSearchField')),
      'mum',
    );
    await tester.pump();
    expect(find.textContaining('team matches'), findsOneWidget);
    expect(find.byType(HighlightText), findsWidgets);
    expect(find.text('Asebu Stars'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('floatingSearchField')),
      'zzz',
    );
    await tester.pump();
    expect(find.text('No match'), findsOneWidget);

    // ✕ closes it and clears the words
    await tester.tap(find.bySemanticsLabel('Close search').first);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingSearchBox), findsNothing);
    expect(find.text('Asebu Stars'), findsOneWidget);
  });

  testWidgets('no pending requests: the "all caught up" picture', (
    tester,
  ) async {
    await _pump(
      tester,
      requests: _requests
          .where((r) => r.status != ApprovalStatus.pending)
          .toList(),
    );
    expect(find.text('No pending requests'), findsOneWidget);
    expect(find.textContaining("You're all caught up"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Changes: nothing waiting shows the same picture', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Changes'));
    await tester.pump();
    expect(find.text('Nothing waiting'), findsOneWidget);
  });

  group('requestLook', () {
    final now = DateTime(2026, 12, 21, 18);
    test('pending counts calendar days', () {
      expect(
        requestLook(
          status: ApprovalStatus.pending,
          sentAt: DateTime(2026, 12, 21, 1),
          now: now,
        ).label,
        'New today',
      );
      expect(
        requestLook(
          status: ApprovalStatus.pending,
          sentAt: DateTime(2026, 12, 20, 23),
          now: now,
        ).label,
        'Waiting 1 day',
      );
    });
    test('approved: suspended first, then "Previously …"', () {
      final a = requestLook(
        status: ApprovalStatus.approved,
        sentAt: null,
        now: now,
        suspended: true,
        previousName: 'Royal FC',
      );
      expect((a.label, a.edge), ('Suspended', CardEdge.bad));
      final b = requestLook(
        status: ApprovalStatus.approved,
        sentAt: null,
        now: now,
        previousName: 'Royal FC',
      );
      expect((b.label, b.edge), ('Previously Royal FC', CardEdge.done));
    });
  });

  test('HighlightText finds every match, any case', () {
    expect(HighlightText.pieces('Ojobi Rangers', 'o'), [
      ('O', true),
      ('j', false),
      ('o', true),
      ('bi Rangers', false),
    ]);
    expect(HighlightText.pieces('Asebu', ''), [('Asebu', false)]);
  });
}
