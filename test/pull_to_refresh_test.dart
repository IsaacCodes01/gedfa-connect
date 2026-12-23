import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/widgets/pull_to_refresh.dart';

/// S11e: pull to refresh, the offline note and the laptop ↻.

/// Counts how often it was started: an invalidate starts it again.
var _starts = 0;
final _countedList = StreamProvider<int>((ref) {
  _starts++;
  return Stream.value(_starts);
});

List<Override> _overrides({required bool online, bool reached = true}) => [
  isOnlineProvider.overrideWith((_) => Stream.value(online)),
  serverReachProvider.overrideWithValue((_) async => reached),
];

Widget _page({required bool online, bool reached = true}) => ProviderScope(
  overrides: _overrides(online: online, reached: reached),
  child: MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: PullToRefresh(
        lists: [_countedList],
        child: Consumer(
          builder: (_, ref, _) {
            final n = ref.watch(_countedList).value ?? 0;
            // Short on purpose: a short list can be pulled too
            return ListView(children: [ListTile(title: Text('Started $n'))]);
          },
        ),
      ),
    ),
  ),
);

double _ballOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(const ValueKey('pullBall')))
    .opacity;

void main() {
  setUp(() => _starts = 0);

  group('refreshLiveLists', () {
    test(
      'online and the server answers: done, the lists start again',
      () async {
        final container = ProviderContainer(
          overrides: _overrides(online: true),
        );
        addTearDown(container.dispose);
        container.listen(isOnlineProvider, (_, _) {});
        container.listen(_countedList, (_, _) {});
        await container.read(isOnlineProvider.future);
        await container.read(_countedList.future);
        expect(_starts, 1);

        final result = await refreshLiveLists(container, [_countedList]);
        expect(result, RefreshResult.done);
        await container.read(_countedList.future);
        expect(_starts, 2);
      },
    );

    test(
      'no answer from the server: failed (the lists still restart)',
      () async {
        final container = ProviderContainer(
          overrides: _overrides(online: true, reached: false),
        );
        addTearDown(container.dispose);
        container.listen(isOnlineProvider, (_, _) {});
        container.listen(_countedList, (_, _) {});
        await container.read(isOnlineProvider.future);
        expect(
          await refreshLiveLists(container, [_countedList]),
          RefreshResult.failed,
        );
      },
    );

    test('offline: nothing is asked, it says offline at once', () async {
      var asked = false;
      final container = ProviderContainer(
        overrides: [
          isOnlineProvider.overrideWith((_) => Stream.value(false)),
          serverReachProvider.overrideWithValue((_) async => asked = true),
        ],
      );
      addTearDown(container.dispose);
      container.listen(isOnlineProvider, (_, _) {});
      await container.read(isOnlineProvider.future);
      expect(
        await refreshLiveLists(container, [_countedList]),
        RefreshResult.offline,
      );
      expect(asked, isFalse);
    });
  });

  group('PullToRefresh', () {
    testWidgets('a pull shows the ball, refreshes, then "Up to date"', (
      tester,
    ) async {
      await tester.pumpWidget(_page(online: true));
      await tester.pump();
      expect(find.text('Started 1'), findsOneWidget);
      expect(_ballOpacity(tester), 0);

      // Pull down (slowly, as a finger does) from the top of a short list
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ListTile)),
      );
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(0, 25));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_ballOpacity(tester), greaterThan(0));
      expect(find.text('Release to refresh'), findsOneWidget);
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('refreshBall')), findsOneWidget);

      // The indicator snaps into place first, then the minimum spin
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(refreshedWords), findsOneWidget);
      expect(find.text('Started 2'), findsOneWidget);

      await tester.pump(refreshNoteTime);
      await tester.pumpAndSettle();
    });

    testWidgets('offline: no spinning, the offline note instead', (
      tester,
    ) async {
      await tester.pumpWidget(_page(online: false));
      await tester.pump();

      await tester.fling(find.byType(ListTile), const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(refreshOfflineWords), findsOneWidget);
      expect(_ballOpacity(tester), 0);
      expect(find.text('Started 1'), findsOneWidget); // nothing fetched

      await tester.pump(refreshNoteTime);
      await tester.pumpAndSettle();
    });
  });

  group('RefreshButton (laptops)', () {
    Widget bar({required bool online}) => ProviderScope(
      overrides: _overrides(online: online),
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          appBar: AppBar(
            actions: [
              RefreshButton(lists: [_countedList]),
            ],
          ),
        ),
      ),
    );

    testWidgets('nothing on a phone', (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(bar(online: true));
      expect(find.byKey(const ValueKey('refreshButton')), findsNothing);
    });

    testWidgets('a ↻ on a laptop that refreshes and says so', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(bar(online: true));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('refreshButton')));
      await tester.pump(refreshMinimum);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(refreshedWords), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('offline on a laptop: the offline words', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(bar(online: false));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('refreshButton')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(refreshOfflineWords), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });
  });
}
