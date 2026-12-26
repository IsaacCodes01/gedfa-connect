import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/team_sheets/domain/sheet_status.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/team_sheets/presentation/widgets/sheet_line.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

/// The team sheet line on the Home card (3.1c; one box since HT4).
void main() {
  final due = DateTime(2026, 11, 14, 14);
  final sheet = TeamSheet(
    fixtureId: 'm1',
    teamId: 'ruf',
    category: Competition.division,
    starters: [for (var i = 0; i < 11; i++) 'p$i'],
    bench: const ['a', 'b', 'c', 'd', 'e'],
    savedAt: DateTime(2026, 11, 10, 16, 12),
  );

  Future<List<String>> pump(WidgetTester tester, SheetStatus status) async {
    final tapped = <String>[];
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SheetLine(
            status: status,
            now: DateTime(2026, 11, 10, 21),
            onOpen: () => tapped.add('open'),
            onView: () => tapped.add('view'),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    return tapped;
  }

  testWidgets('not started: gold, Make it', (tester) async {
    final tapped = await pump(
      tester,
      SheetStatus(SheetState.notStarted, due: due),
    );
    expect(find.text('Team sheet: not started'), findsOneWidget);
    expect(find.text('Due Sat, 2:00 pm'), findsOneWidget);
    await tester.tap(find.text('Make it'));
    expect(tapped, ['open']);
  });

  testWidgets('saved: green, a tap shows the sheet', (tester) async {
    final tapped = await pump(
      tester,
      SheetStatus(SheetState.saved, due: due, sheet: sheet),
    );
    expect(find.text('You can change it until Sat, 2:00 pm'), findsOneWidget);
    await tester.tap(find.text('Team sheet saved · 16 players'));
    expect(tapped, ['view']);
  });

  testWidgets('locked: a tap still shows it', (tester) async {
    final tapped = await pump(
      tester,
      SheetStatus(SheetState.locked, due: due, sheet: sheet),
    );
    await tester.tap(find.text('Team sheet locked · 16 players'));
    expect(tapped, ['view']);
  });

  testWidgets('missed: red, nothing to tap', (tester) async {
    await pump(tester, SheetStatus(SheetState.missed, due: due));
    expect(find.text('No team sheet'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });
}
