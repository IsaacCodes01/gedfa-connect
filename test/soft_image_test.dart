import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/widgets/soft_image.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/player_photo.dart';
import 'package:gedfa_connect/features/settings/data/data_saver_provider.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_pictures.dart';

// My team 2, C: a photo or logo is never empty while it loads

void main() {
  var next = 0;

  /// A new link each time: the app remembers the ones it showed.
  String link() => 'https://pictures/${next++}';

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    bool calm = false,
    bool saver = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          if (saver) dataSaverProvider.overrideWith(_SaverOn.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: calm),
            child: Scaffold(body: Center(child: child)),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double seen(WidgetTester tester) => [
    for (final o in tester.widgetList<Opacity>(
      find.ancestor(of: find.byType(RawImage), matching: find.byType(Opacity)),
    ))
      o.opacity,
  ].fold(1, (a, b) => a * b);

  final boxes = <String, (Widget Function(String?), Finder)>{
    'the initials of a player': (
      (url) => PlayerAvatar(name: 'Kwame Asante', url: url),
      find.text('KA'),
    ),
    'the human icon of a passport photo': (
      (url) => PassportPhoto(name: 'Kwame Asante', url: url),
      find.byIcon(Icons.person),
    ),
    'the letters of a team': (
      (url) => TeamLogo(label: 'RUF', color: Colors.green, url: url),
      find.text('RUF'),
    ),
  };

  for (final MapEntry(key: name, value: (build, placeholder))
      in boxes.entries) {
    testWidgets('$name: while it loads, a soft fade, then the picture', (
      tester,
    ) async {
      final net = FakePictures.start();
      final png = await onePng(tester, Colors.red);
      final url = link();
      await show(tester, build(null));
      expect(placeholder, findsOneWidget);
      final size = tester.getSize(find.byWidgetPredicate(_isBox));

      await show(tester, build(url));
      expect(placeholder, findsOneWidget);
      expect(tester.getSize(find.byWidgetPredicate(_isBox)), size);

      net.send(url, png);
      await settleImages(tester);
      expect(placeholder, findsOneWidget, reason: 'under the new picture');
      expect(seen(tester), lessThan(0.5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(seen(tester), inExclusiveRange(0.5, 1));
      await tester.pump(const Duration(milliseconds: 120));
      expect(seen(tester), 1);
      expect(placeholder, findsNothing);
      expect(tester.getSize(find.byWidgetPredicate(_isBox)), size);

      // The same picture again: there at once
      await show(tester, const SizedBox());
      await tester.pumpWidget(const SizedBox());
      await show(tester, build(url));
      expect(placeholder, findsNothing);
      expect(seen(tester), 1);
      expect(net.asked, [url]);
      net.stop();
    });

    testWidgets('$name: stays when the picture cannot come', (tester) async {
      final net = FakePictures.start();
      final url = link();
      await show(tester, build(url));
      net.fail(url);
      await settleImages(tester);
      expect(placeholder, findsOneWidget);
      expect(tester.takeException(), isNull);
      net.stop();
    });
  }

  testWidgets('less motion asked: no fade', (tester) async {
    final net = FakePictures.start();
    final url = link();
    final png = await onePng(tester, Colors.red);
    await show(
      tester,
      PlayerAvatar(name: 'Kwame Asante', url: url),
      calm: true,
    );
    expect(find.text('KA'), findsOneWidget);
    net.send(url, png);
    await settleImages(tester);
    expect(find.text('KA'), findsNothing);
    expect(seen(tester), 1);
    net.stop();
  });

  testWidgets('Data saver: the initials, and nothing is downloaded', (
    tester,
  ) async {
    final net = FakePictures.start();
    await show(
      tester,
      PlayerAvatar(name: 'Kwame Asante', url: link()),
      saver: true,
    );
    expect(find.text('KA'), findsOneWidget);
    expect(find.byType(SoftImage), findsNothing);
    expect(net.asked, isEmpty);
    net.stop();
  });

  testWidgets('a team without a logo link: its letters', (tester) async {
    await show(
      tester,
      const TeamLogo(label: 'RUF', color: Colors.green, url: ''),
    );
    expect(find.text('RUF'), findsOneWidget);
    expect(find.byType(SoftImage), findsNothing);
  });
}

bool _isBox(Widget w) =>
    w is PlayerAvatar || w is PassportPhoto || w is TeamLogo;

class _SaverOn extends DataSaverNotifier {
  @override
  bool build() => true;
}
