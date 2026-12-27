import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/app_shell.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

/// MT-a: Isaac's pictures (crest, calendar, passing) as icons.
void main() {
  test('each stand-in has its picture, a normal icon has none', () {
    expect(AppIcons.pictureOf(AppIcons.teamCrest),
        'assets/images/football-club.png');
    expect(AppIcons.pictureOf(AppIcons.fixtures), 'assets/images/calendar.png');
    expect(AppIcons.pictureOf(AppIcons.players), 'assets/images/passing.png');
    expect(AppIcons.pictureOf(AppIcons.profiles), 'assets/images/resume.png');
    expect(AppIcons.pictureOf(AppIcons.standings), 'assets/images/ladder.png');
    expect(AppIcons.pictureOf(Icons.home_rounded), isNull);
    for (final picture in [
      'assets/images/football-club.png',
      'assets/images/calendar.png',
      'assets/images/passing.png',
      'assets/images/resume.png',
      'assets/images/ladder.png',
    ]) {
      expect(File(picture).existsSync(), isTrue, reason: picture);
    }
  });

  testWidgets('AppIcon draws the picture in the colour asked for',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Row(children: [
        AppIcon(AppIcons.teamCrest, size: 16, color: Colors.red),
        AppIcon(Icons.home_rounded, size: 16),
      ]),
    ));
    final picture = tester.widget<ImageIcon>(find.byType(ImageIcon));
    expect((picture.image as AssetImage).assetName,
        'assets/images/football-club.png');
    expect(picture.color, Colors.red);
    expect(picture.size, 16);
    // The normal icon is still a normal Icon
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
  });

  test('the tabs use the pictures (Teams, Players, Fixtures)', () {
    IconData iconOf(List<ShellDestination> tabs, String label) =>
        tabs.firstWhere((d) => d.label == label).icon;
    expect(iconOf(adminDestinations, 'Teams'), AppIcons.teamCrest);
    expect(iconOf(adminDestinations, 'Players'), AppIcons.players);
    expect(iconOf(adminDestinations, 'Fixtures'), AppIcons.fixtures);
    expect(iconOf(teamDestinations, 'Fixtures'), AppIcons.fixtures);
    expect(iconOf(teamDestinations, 'Profiles'), AppIcons.profiles);
  });

  test('no shield icon is left for a team (MT1: the crest everywhere)', () {
    // The only shield left is My profile's "Delete my account" (a safety
    // shield, not a team).
    final hits = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'(Icons|Symbols)\.shield').hasMatch(lines[i])) {
          hits.add('${file.path.replaceAll('\\', '/')}:${i + 1}');
        }
      }
    }
    expect(hits.length, 1, reason: hits.join('\n'));
    expect(hits.single, contains('my_profile_screen.dart'));
  });
}
