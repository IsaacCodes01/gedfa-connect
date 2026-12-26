// HT1, for every role: the selected tab's pill with the gold lower edge
// (bottom bar and laptop side bar), a tap on the tab you are on, and the boot
// for assists (mockup ht-home-screens.html, "Everyone").
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/app_shell.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/gold_edge_pill.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/season_stats_card.dart';
import 'package:gedfa_connect/features/match_reports/presentation/widgets/event_icons.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_change_repository.dart';
import 'package:go_router/go_router.dart';

final _roles = {
  'referee': refereeDestinations,
  'team': teamDestinations,
  'fa': adminDestinations,
};

/// A long page: a row that swipes sideways, then 60 lines.
Widget _long(String name) => Scaffold(
  body: ListView(
    key: ValueKey('list $name'),
    children: [
      SizedBox(
        height: 40,
        child: ListView(
          key: ValueKey('swipe $name'),
          scrollDirection: Axis.horizontal,
          children: [for (var i = 0; i < 30; i++) Text('swipe $i   ')],
        ),
      ),
      for (var i = 0; i < 60; i++)
        SizedBox(height: 40, child: Text('$name $i')),
    ],
  ),
);

/// The real [AppShell] with small pages: tab i is `/i`, a page on it `/i/page`.
Future<GoRouter> _pump(
  WidgetTester tester,
  List<ShellDestination> tabs, {
  Size size = const Size(390, 844),
  bool dark = false,
  bool calm = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/0',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, state, shell) => AppShell(
          navigationShell: shell,
          destinations: tabs,
          openedFromHome: state.uri.queryParameters['from'] == 'home',
        ),
        branches: [
          for (var i = 0; i < tabs.length; i++)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/$i',
                  builder: (_, _) => _long('tab$i'),
                  routes: [
                    GoRoute(path: 'page', builder: (_, _) => _long('page$i')),
                  ],
                ),
              ],
            ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        faTeamsWaitingCountProvider.overrideWithValue(3),
        pendingPlayerCountProvider.overrideWithValue(12),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: calm),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

ScrollPosition _position(WidgetTester tester, String key) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

Future<void> _tapTab(WidgetTester tester, String label) => tester.tap(
  find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is NavigationBar || w is NavigationRail,
    ),
    matching: find.text(label),
  ),
);

void main() {
  test('the gold is only the lower edge, 3 px in the middle', () {
    const pill = GoldEdgePill(gold: AppColors.ghanaGold);
    final gold = pill.goldEdge(const Rect.fromLTWH(0, 0, 64, 32));
    expect(gold.contains(const Offset(32, 31)), isTrue);
    expect(gold.contains(const Offset(32, 29.5)), isTrue);
    expect(gold.contains(const Offset(32, 28)), isFalse);
    expect(gold.contains(const Offset(32, 1)), isFalse);
    // Never outside the pill's round corners
    expect(gold.contains(const Offset(1, 31)), isFalse);
  });

  for (final MapEntry(key: role, value: tabs) in _roles.entries) {
    for (final (name, size) in const [
      ('phone', Size(390, 844)),
      ('laptop', Size(1280, 800)),
    ]) {
      for (final dark in [false, true]) {
        testWidgets('$role, $name, ${dark ? 'dark' : 'light'}: one gold-edged '
            'pill', (tester) async {
          await _pump(tester, tabs, size: size, dark: dark);
          expect(tester.takeException(), isNull);
          final bar = find.byType(
            name == 'phone' ? NavigationBar : NavigationRail,
          );
          expect(bar, findsOneWidget);

          final out = Platform.environment['TABS_OUT'];
          final layer = tester.renderObject<RenderRepaintBoundary>(
            find.byType(RepaintBoundary).first,
          );
          // Count the gold pixels on Home's pill only (the numbers on the
          // FA's other tabs are gold too)
          final box = tester.getRect(find.byType(NavigationIndicator).first);
          await tester.runAsync(() async {
            final image = await layer.toImage();
            final bytes = (await image.toByteData())!;
            var gold = 0;
            for (var y = box.top.ceil(); y < box.bottom.floor(); y++) {
              for (var x = box.left.ceil(); x < box.right.floor(); x++) {
                final rgb = bytes.getUint32((y * image.width + x) * 4) >> 8;
                if (rgb == 0xFCD116) gold++;
              }
            }
            expect(gold, greaterThan(80));
            if (out != null) {
              final png = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              File('$out/$role-$name-${dark ? 'dark' : 'light'}.png')
                ..createSync(recursive: true)
                ..writeAsBytesSync(png!.buffer.asUint8List());
            }
          });
        });
      }

      testWidgets('$role, $name: a tap on the tab you are on goes to the top', (
        tester,
      ) async {
        await _pump(tester, tabs, size: size);
        final swipe = _position(tester, 'swipe tab0')..jumpTo(50);
        final list = _position(tester, 'list tab0')..jumpTo(30);
        await tester.pump();
        await _tapTab(tester, 'Home');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        // Smoothly: on its way, not there at once
        expect(list.pixels, inExclusiveRange(0, 30));
        await tester.pumpAndSettle();
        expect(list.pixels, 0);
        // A sideways row stays where it was
        expect(swipe.pixels, 50);
      });
    }
  }

  testWidgets('a page open on the tab: the first tap closes it, the next one '
      'scrolls', (tester) async {
    final router = await _pump(tester, teamDestinations);
    _position(tester, 'list tab0').jumpTo(600);
    router.push('/0/page');
    await tester.pumpAndSettle();
    expect(find.text('page0 0'), findsOneWidget);

    await _tapTab(tester, 'Home');
    await tester.pumpAndSettle();
    expect(find.text('page0 0'), findsNothing);
    expect(_position(tester, 'list tab0').pixels, 600);

    await _tapTab(tester, 'Home');
    await tester.pumpAndSettle();
    expect(_position(tester, 'list tab0').pixels, 0);
  });

  testWidgets('another tab keeps its place; it only opens', (tester) async {
    await _pump(tester, teamDestinations);
    _position(tester, 'list tab0').jumpTo(600);
    await _tapTab(tester, 'Squad');
    await tester.pumpAndSettle();
    expect(find.text('tab1 0'), findsOneWidget);
    await _tapTab(tester, 'Home');
    await tester.pumpAndSettle();
    expect(_position(tester, 'list tab0').pixels, 600);
  });

  testWidgets('a tab opened from Home: the first tap makes it a normal tab', (
    tester,
  ) async {
    final router = await _pump(tester, adminDestinations);
    router.go('/1?from=home');
    await tester.pumpAndSettle();
    await _tapTab(tester, 'Teams');
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/1');
  });

  testWidgets('with less motion it jumps to the top', (tester) async {
    await _pump(tester, teamDestinations, calm: true);
    final list = _position(tester, 'list tab0')..jumpTo(600);
    await _tapTab(tester, 'Home');
    await tester.pump();
    expect(list.pixels, 0);
  });

  testWidgets('Season stats: the boot for Most assists, no compass arrow', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: SeasonStatsCard(wide: false)),
      ),
    );
    final boot = tester.widget<MatchIcon>(find.byType(MatchIcon));
    expect(boot.glyph, MatchGlyph.assist);
    expect(boot.color, AppColors.ghanaGold);
    expect(find.byIcon(Icons.assistant_navigation), findsNothing);
  });
}
