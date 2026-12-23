import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/startup_gate.dart';
import 'package:gedfa_connect/app/startup_screen.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/loading.dart';
import 'package:gedfa_connect/features/auth/presentation/widgets/auth_widgets.dart';

/// R-a2 / SO-b: the start-up keeps the splash's logo size, rises, breathes,
/// glides into Log in.
void main() {
  const logoLabel = 'GEDFA, Gomoa East District Football Association';

  Widget app(Widget child, {bool reduceMotion = false}) => MaterialApp(
    theme: AppTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 740),
        disableAnimations: reduceMotion,
      ),
      child: child,
    ),
  );

  /// The box the start-up screen puts its logo in (left, top, width).
  Positioned logoBox(WidgetTester tester) => tester.widget<Positioned>(
    find
        .ancestor(
          of: find.bySemanticsLabel(logoLabel),
          matching: find.byType(Positioned),
        )
        .first,
  );

  double logoCenterY(Positioned box) => box.top! + box.width! * 237 / 728 / 2;

  testWidgets('starts at the splash size in the middle, rises, never grows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const StartupView()));
    var box = logoBox(tester);
    expect(box.width, splashLogoWidth);
    expect(logoCenterY(box), closeTo(740 / 2, 0.5));

    await tester.pump(const Duration(milliseconds: 400));
    expect(logoBox(tester).width, splashLogoWidth); // halfway: same size

    await tester.pump(const Duration(milliseconds: 500));
    box = logoBox(tester);
    expect(box.width, splashLogoWidth);
    expect(logoCenterY(box), closeTo(740 * 0.40, 0.5));
  });

  testWidgets('the breath swells only the logo (SO-b light breathing)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const StartupView()));
    // Each animation's clock starts on the frame after it is switched on
    await tester.pump(const Duration(milliseconds: 100)); // the rise starts
    await tester.pump(const Duration(milliseconds: 800)); // in place
    await tester.pump(); // the breath starts
    await tester.pump(const Duration(milliseconds: 1100)); // nearly full

    final swell = tester.widget<ScaleTransition>(
      find
          .ancestor(
            of: find.bySemanticsLabel(logoLabel),
            matching: find.byType(ScaleTransition),
          )
          .first,
    );
    expect(swell.scale.value, greaterThan(1.04));
    // Its box is not touched: the screen isn't rebuilt for the breath
    expect(logoBox(tester).width, splashLogoWidth);
    // The glow is the ready-made picture, faded in
    final glow = find.image(
      const AssetImage('assets/images/gedfa_logo_glow.png'),
    );
    expect(glow, findsOneWidget);
    final fade = tester.widget<FadeTransition>(
      find.ancestor(of: glow, matching: find.byType(FadeTransition)).first,
    );
    expect(fade.opacity.value, greaterThan(0.4));
  });

  test('the glow picture is in the app', () {
    expect(File('assets/images/gedfa_logo_glow.png').existsSync(), isTrue);
  });

  testWidgets('glides into the exact spot of Log in\'s logo', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var glided = 0;
    Widget view(bool glide) =>
        app(StartupView(glideToLogin: glide, onGlided: () => glided++));
    await tester.pumpWidget(view(false));
    await tester.pump(const Duration(seconds: 2));

    await tester.pumpWidget(view(true));
    await tester.pump(const Duration(milliseconds: 700));
    expect(glided, 1);
    final box = logoBox(tester);
    expect(box.width, AuthScaffold.loginLogoWidth);
    expect(
      logoCenterY(box),
      closeTo(AuthScaffold.heroCenterY(0, AuthScaffold.loginHeroHeight), 0.5),
    );
  });

  testWidgets('Log in draws its logo where the glide ends', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const logoHeight = AuthScaffold.loginLogoWidth * 237 / 728;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AuthScaffold(
          heroHeight: AuthScaffold.loginHeroHeight,
          hero: SizedBox(
            key: Key('hero'),
            width: AuthScaffold.loginLogoWidth,
            height: logoHeight,
          ),
          card: SizedBox(height: 300),
        ),
      ),
    );
    final rect = tester.getRect(find.byKey(const Key('hero')));
    expect(rect.width, AuthScaffold.loginLogoWidth);
    expect(rect.center.dx, 180);
    expect(
      rect.center.dy,
      closeTo(AuthScaffold.heroCenterY(0, AuthScaffold.loginHeroHeight), 0.5),
    );
  });

  testWidgets('less motion: in place at once, the glide ends at once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var glided = 0;
    Widget view(bool glide) => app(
      StartupView(glideToLogin: glide, onGlided: () => glided++),
      reduceMotion: true,
    );
    await tester.pumpWidget(view(false));
    expect(logoBox(tester).width, splashLogoWidth);
    expect(logoCenterY(logoBox(tester)), closeTo(740 * 0.40, 0.5));

    await tester.pumpWidget(view(true));
    await tester.pump();
    expect(glided, 1);
    expect(logoBox(tester).width, AuthScaffold.loginLogoWidth);
  });

  testWidgets('shown again later (after Log in): in place at once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const StartupView(entrance: false)));
    expect(logoBox(tester).width, splashLogoWidth);
  });

  group('S11a one welcome per app open', () {
    testWidgets('the greeting shows once, then the lines, never again', (
      tester,
    ) async {
      await tester.pumpWidget(app(const StartupView()));
      final greeting = greetingFor(DateTime.now().hour);
      expect(find.text(greeting), findsOneWidget);
      // A new line every 2 s; each fades in over the next frames
      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < startupLines.length; i++) {
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text(greeting), findsNothing);
        expect(find.text(startupLines[i]), findsOneWidget);
      }
    });

    testWidgets('carries on after the line the web ball showed last', (
      tester,
    ) async {
      // The web showed "Warming up…" and "Pumping the balls…"
      await tester.pumpWidget(app(const StartupView(carryOnAfter: 1)));
      expect(find.text(greetingFor(DateTime.now().hour)), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(startupLines[2]), findsOneWidget);
      expect(find.text(startupLines[0]), findsNothing);
    });

    testWidgets('after Log in: no greeting, no lines, the ball and '
        '"Signing you in" under the logo in the middle', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        app(const StartupView(entrance: false, signingIn: true)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Signing you in...'), findsOneWidget);
      expect(find.byType(RollingBall), findsOneWidget);
      expect(logoCenterY(logoBox(tester)), closeTo(740 / 2, 0.5));

      await tester.pump(const Duration(seconds: 5));
      expect(find.text(greetingFor(DateTime.now().hour)), findsNothing);
      for (final line in startupLines) {
        expect(find.text(line), findsNothing);
      }
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('after Log in with no answer: the same trouble card', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          const StartupView(
            entrance: false,
            signingIn: true,
            trouble: StartupTrouble.noInternet,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('No internet connection'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Signing you in...'), findsNothing);
    });

    test('the web start rolls the same lines as the app', () {
      final html = File('web/index.html').readAsStringSync();
      for (final line in startupLines) {
        final escaped = line.replaceAll('…', r'\u2026');
        expect(html.contains('"$escaped"'), isTrue, reason: line);
      }
    });
  });

  group('S3 no internet', () {
    test('waits 8 s; the message depends on the network', () {
      expect(startupWaitLimit, const Duration(seconds: 8));
      expect(StartupTrouble.of(online: false), StartupTrouble.noInternet);
      expect(StartupTrouble.of(online: true), StartupTrouble.connectionDropped);
    });

    testWidgets('the message takes the place of the lines and the bar', (
      tester,
    ) async {
      await tester.pumpWidget(app(const StartupView()));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      await tester.pumpWidget(
        app(const StartupView(trouble: StartupTrouble.connectionDropped)),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Connection dropped'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      // The name stays
      expect(find.text('Gedfa Connect'), findsOneWidget);
    });

    testWidgets('Try again: the lines start over, without the greeting', (
      tester,
    ) async {
      await tester.pumpWidget(app(const StartupView()));
      await tester.pump(const Duration(seconds: 9));
      await tester.pumpWidget(
        app(const StartupView(trouble: StartupTrouble.noInternet)),
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.pumpWidget(app(const StartupView(attempt: 1)));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(startupLines.first), findsOneWidget);
      expect(find.text('No internet connection'), findsNothing);
    });
  });

  group('the gate', () {
    test('closed, then open; Log in asks about the glide once', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final gate = container.read(startupGateProvider.notifier);

      expect(container.read(startupGateProvider), isFalse);
      gate.open(glideToLogin: true);
      expect(container.read(startupGateProvider), isTrue);
      expect(gate.glideToLogin, isTrue);
      expect(gate.takeGlide(), isTrue);
      expect(gate.takeGlide(), isFalse);
    });

    test('remembers the first page asked for, once', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final gate = container.read(startupGateProvider.notifier);

      gate.rememberWanted('/admin/teams');
      gate.rememberWanted('/admin/home');
      expect(gate.takeWanted(), '/admin/teams');
      expect(gate.takeWanted(), isNull);
    });

    test('the minimum is 2.5 s (Isaac)', () {
      expect(startupMinimum, const Duration(milliseconds: 2500));
    });
  });
}
