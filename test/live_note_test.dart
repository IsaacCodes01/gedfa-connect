import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/live_note.dart';

/// SO-a2: the line at the bottom of every Home.
void main() {
  Widget app({required bool online}) => ProviderScope(
    overrides: [isOnlineProvider.overrideWith((ref) => Stream.value(online))],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(body: Center(child: LiveNote())),
    ),
  );

  testWidgets('online: live', (tester) async {
    await tester.pumpWidget(app(online: true));
    await tester.pump();
    expect(find.text(liveNoteText), findsOneWidget);
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
  });

  testWidgets('offline: what you saw last time', (tester) async {
    await tester.pumpWidget(app(online: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(savedCopyNoteText), findsOneWidget);
    expect(find.byIcon(Icons.history_rounded), findsOneWidget);
    expect(find.text(liveNoteText), findsNothing);
  });
}
