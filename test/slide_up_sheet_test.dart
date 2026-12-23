import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/features/settings/presentation/more_screen.dart';

/// BK2 (Isaac, 22 Dec 2026): boxes where you type a lot, and Log out,
/// slide up from the bottom; short answers stay pop-ups.
void main() {
  Future<void> pumpButton(
    WidgetTester tester,
    Future<void> Function(BuildContext context) onTap, {
    bool dark = false,
    Size size = const Size(360, 640),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => onTap(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  group('text sheet', () {
    testWidgets('grey until long enough, then returns the trimmed words', (
      tester,
    ) async {
      String? got = 'untouched';
      await pumpButton(tester, (context) async {
        got = await showTextSheet(
          context,
          icon: Icons.event_busy_rounded,
          title: 'Cancel this match?',
          label: 'Reason (teams see this)',
          minLength: 3,
          action: 'Cancel match',
          cancel: 'Keep it',
          danger: true,
        );
      });
      expect(tester.takeException(), isNull);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Cancel this match?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ab');
      await tester.pump();
      await tester.tap(find.text('Cancel match'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget); // too short

      await tester.enterText(find.byType(TextField), '  Pitch flooded  ');
      await tester.pump();
      expect(find.text('17 / 200'), findsOneWidget);
      await tester.tap(find.text('Cancel match'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(got, 'Pitch flooded');
    });

    testWidgets('Keep it closes it with nothing', (tester) async {
      String? got = 'untouched';
      await pumpButton(tester, (context) async {
        got = await showTextSheet(
          context,
          icon: Icons.event_busy_rounded,
          title: 'Cancel this match?',
          label: 'Reason',
          action: 'Cancel match',
          cancel: 'Keep it',
        );
      });
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();
      expect(got, isNull);
    });

    for (final dark in [false, true]) {
      testWidgets('rides above the keyboard${dark ? ' (dark)' : ''}', (
        tester,
      ) async {
        await pumpButton(tester, (context) async {
          await showTextSheet(
            context,
            icon: Icons.sports_rounded,
            title: "Can't make it?",
            label: 'Why? *',
            action: 'Tell the FA',
          );
        }, dark: dark);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final box = tester.getRect(find.byType(TextField));
        expect(box.bottom, lessThan(640 - 300));
        expect(
          tester.getRect(find.text('Tell the FA')).bottom,
          lessThan(640 - 300),
        );
      });
    }
  });

  group('S11g typing on a phone', () {
    test('a sheet is never taller than what you can see', () {
      // 640 tall, a 300 keyboard, a 24 status bar: 640 - 300 - 24 - 72
      expect(sheetMaxHeight(640, keyboard: 300, top: 24), 244);
      expect(sheetMaxHeight(640, keyboard: 0), 568);
      // A tiny space still leaves a little to scroll
      expect(sheetMaxHeight(400, keyboard: 350), 120);
    });

    testWidgets('the box gets the keyboard only after the slide', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showTextSheet(
                  context,
                  icon: Icons.sports_rounded,
                  title: "Can't make it?",
                  label: 'Why? *',
                  action: 'Tell the FA',
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      bool focused() => tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode
          .hasFocus;
      expect(focused(), isFalse); // still sliding up
      await tester.pumpAndSettle();
      expect(focused(), isTrue);
    });

    testWidgets('a long sheet over the keyboard stays below the top', (
      tester,
    ) async {
      await pumpButton(tester, (context) async {
        await showTextSheet(
          context,
          icon: Icons.sports_rounded,
          title: "Can't make it?",
          message: List.filled(40, 'A long explanation line.').join(' '),
          label: 'Why? *',
          action: 'Tell the FA',
        );
      });
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The sheet's top stays in sight (the words scroll inside it, so
      // the box you type in shows)
      final sheet = tester.getRect(find.byType(BottomSheet));
      expect(sheet.top, greaterThan(0));
      expect(
        tester.getRect(find.byType(TextField)).bottom,
        lessThan(640 - 300),
      );
      expect(sheet.bottom, lessThanOrEqualTo(640));
      expect(
        tester.getRect(find.byType(SingleChildScrollView).last).bottom,
        lessThanOrEqualTo(640 - 300),
      );
    });
  });

  group('Log out sheet', () {
    for (final dark in [false, true]) {
      testWidgets(
        'red circle, same words, side by side${dark ? ' (dark)' : ''}',
        (tester) async {
          bool? got;
          await pumpButton(tester, (context) async {
            got = await showSlideUpSheet<bool>(
              context,
              builder: (_) => const LogOutSheet(),
            );
          }, dark: dark);
          expect(tester.takeException(), isNull);
          expect(find.byType(BottomSheet), findsOneWidget);
          expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
          expect(find.text('Log out?'), findsOneWidget);
          expect(
            find.textContaining("You'll need to log in again"),
            findsOneWidget,
          );
          final cancel = tester.getRect(find.text('Cancel'));
          final out = tester.getRect(find.text('Log out'));
          expect((cancel.center.dy - out.center.dy).abs(), lessThan(2));
          expect(cancel.left, lessThan(out.left));

          await tester.tap(find.text('Log out'));
          await tester.pumpAndSettle();
          expect(got, isTrue);
        },
      );
    }

    testWidgets('Cancel says no', (tester) async {
      bool? got;
      await pumpButton(tester, (context) async {
        got = await showSlideUpSheet<bool>(
          context,
          builder: (_) => const LogOutSheet(),
        );
      });
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(got, isFalse);
    });
  });
}
