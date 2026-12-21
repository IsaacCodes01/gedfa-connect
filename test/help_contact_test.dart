import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/league/domain/league_settings.dart';
import 'package:gedfa_connect/features/league/presentation/league_settings_screen.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/settings/data/app_version_provider.dart';
import 'package:gedfa_connect/features/settings/domain/help_contact.dart';
import 'package:gedfa_connect/features/settings/presentation/help_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// MS-d (mockup S8): Help & contact, and the chairman's contact card in
/// League settings.

const _filled = LeagueSettings(
  contactPhone: '024 123 4567',
  contactWhatsApp: '024 123 4567',
  contactEmail: 'office@gedfa.org',
  officePlace: 'FA office, Apam',
  officeDirections: 'Near the district assembly',
  officeDays: [1, 2, 3, 4, 5],
);

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  UserRole role = UserRole.teamAdmin,
  bool chairman = false,
  LeagueSettings settings = const LeagueSettings(),
  Brightness brightness = Brightness.light,
  Size size = const Size(360, 740),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final router = GoRouter(
    initialLocation: Routes.teamMore,
    routes: [GoRoute(path: Routes.teamMore, builder: (_, _) => page)],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) =>
              Stream.value(AppUser(uid: 'u', role: role, isChairman: chairman)),
        ),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        leagueSettingsProvider.overrideWith((ref) => Stream.value(settings)),
        settingsHistoryProvider.overrideWith((ref) => Stream.value(const [])),
        appVersionProvider.overrideWith((ref) async => '1.0.0 (12)'),
        allPlayersProvider.overrideWith((ref) => Stream.value(const [])),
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
  group('the sums', () {
    test('days as people write them', () {
      expect(daysText([1, 2, 3, 4, 5]), 'Mon–Fri');
      expect(daysText([1, 3, 5]), 'Mon, Wed, Fri');
      expect(daysText([1, 2, 3, 6]), 'Mon–Wed, Sat');
      expect(daysText([6, 7]), 'Sat, Sun');
    });

    test('times as people say them', () {
      expect(clockText(480), '8 am');
      expect(clockText(510), '8:30 am');
      expect(clockText(720), '12 pm');
      expect(clockText(1020), '5 pm');
      expect(clockText(0), '12 am');
    });

    test('hours text; nothing when no days', () {
      expect(hoursText([1, 2, 3, 4, 5], 480, 1020), 'Mon–Fri, 8 am – 5 pm');
      expect(hoursText(const [], 480, 1020), isNull);
    });

    test('open now: the right day, from opening to just before closing', () {
      const days = [1, 2, 3, 4, 5];
      // Mon 21 Dec 2026
      expect(isOfficeOpen(days, 480, 1020, DateTime(2026, 12, 21, 8)), isTrue);
      expect(
        isOfficeOpen(days, 480, 1020, DateTime(2026, 12, 21, 16, 59)),
        isTrue,
      );
      expect(
        isOfficeOpen(days, 480, 1020, DateTime(2026, 12, 21, 17)),
        isFalse,
      );
      expect(isOfficeOpen(days, 480, 1020, DateTime(2026, 12, 21, 7)), isFalse);
      // Sat 26 Dec
      expect(
        isOfficeOpen(days, 480, 1020, DateTime(2026, 12, 26, 10)),
        isFalse,
      );
    });

    test('WhatsApp, email and map links', () {
      expect(whatsAppChatLink('024 123 4567'), 'https://wa.me/233241234567');
      expect(
        whatsAppChatLink('+233 24 123 4567'),
        'https://wa.me/233241234567',
      );
      expect(whatsAppChatLink(''), isNull);
      expect(mailLink('office@gedfa.org'), 'mailto:office@gedfa.org');
      expect(
        mailLink('office@gedfa.org', subject: 'A problem'),
        'mailto:office@gedfa.org?subject=A%20problem',
      );
      expect(mapLink('FA office, Apam'), contains('FA%20office%2C%20Apam'));
    });

    test('contact changes are saved and read back, days compared by value', () {
      final back = LeagueSettings.fromMap(_filled.toMap());
      expect(back.contactEmail, 'office@gedfa.org');
      expect(back.officeDays, [1, 2, 3, 4, 5]);
      expect(back.changesFrom(_filled), isEmpty);
      final changed = back.copyWith(officeDays: [1, 2, 3]);
      expect(changed.changesFrom(back).keys, ['officeDays']);
      expect(settingText('officeDays', [1, 2, 3]), 'Mon–Wed');
      expect(settingText('officeOpens', 510), '8:30 am');
      expect(settingText('contactPhone', ''), 'not set');
      expect(LeagueSettings.chairmanOnly, contains('contactEmail'));
    });
  });

  group('Help & contact page', () {
    for (final brightness in Brightness.values) {
      testWidgets('filled in, ${brightness.name}: buttons, office, hours', (
        tester,
      ) async {
        await _pump(
          tester,
          const HelpScreen(),
          settings: _filled,
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('How can we help?'), findsOneWidget);
        expect(find.textContaining('Mon–Fri, 8 am – 5 pm'), findsOneWidget);
        expect(find.text('Call'), findsOneWidget);
        expect(find.text('WhatsApp'), findsOneWidget);
        expect(find.text('Email'), findsOneWidget);
        expect(find.text('FA office, Apam'), findsOneWidget);
        expect(find.text('Map'), findsOneWidget);
      });
    }

    testWidgets("the hero's words sit in the middle of the card", (
      tester,
    ) async {
      // A wide screen: the old code left the words at the card's left
      await _pump(
        tester,
        const HelpScreen(),
        settings: _filled,
        size: const Size(900, 800),
      );
      final card = tester.getRect(
        find
            .ancestor(
              of: find.text('How can we help?'),
              matching: find.byType(Stack),
            )
            .first,
      );
      for (final words in [
        'How can we help?',
        'The Gomoa East District FA office',
      ]) {
        expect(
          tester.getCenter(find.text(words)).dx,
          moreOrLessEquals(card.center.dx, epsilon: 1),
        );
      }
    });

    testWidgets('nothing added yet: says so, and a tap explains', (
      tester,
    ) async {
      await _pump(tester, const HelpScreen());
      expect(find.text('Office hours not added yet'), findsOneWidget);
      expect(find.text('Not added yet'), findsNWidgets(4));
      expect(find.text('Map'), findsNothing);
      await tester.tap(find.text('Call'));
      await tester.pump();
      expect(
        find.text("The FA hasn't added a phone number yet."),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('team guides; tap one to open it', (tester) async {
      await _pump(tester, const HelpScreen());
      await tester.scrollUntilVisible(find.text('Make a team sheet'), 200);
      expect(find.text('Add a player'), findsOneWidget);
      expect(find.textContaining('locks 1 hour'), findsNothing);
      await tester.ensureVisible(find.text('Make a team sheet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make a team sheet'));
      await tester.pumpAndSettle();
      expect(find.textContaining('locks 1 hour'), findsOneWidget);
    });

    testWidgets('a referee gets the referee guides', (tester) async {
      await _pump(tester, const HelpScreen(), role: UserRole.referee);
      await tester.scrollUntilVisible(find.text("Can't make a match"), 200);
      expect(find.text('Add a player'), findsNothing);
    });

    testWidgets('the FA gets the FA guides', (tester) async {
      await _pump(tester, const HelpScreen(), role: UserRole.faAdmin);
      await tester.scrollUntilVisible(find.text('Make the season'), 200);
      expect(find.text('Add a player'), findsNothing);
    });
  });

  group('League settings › Help & contact', () {
    testWidgets('the chairman sees Edit pills; empty ones Not added yet', (
      tester,
    ) async {
      await _pump(
        tester,
        const LeagueSettingsScreen(),
        role: UserRole.faAdmin,
        chairman: true,
      );
      await tester.scrollUntilVisible(find.text('Office hours'), 200);
      expect(find.text('Office phone'), findsOneWidget);
      expect(find.text('Not added yet'), findsWidgets);
      await tester.ensureVisible(find.text('Edit').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit').last);
      await tester.pumpAndSettle();
      expect(find.text('Open on'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Saturday'));
      await tester.pump();
      expect(find.text('Sat, 8 am – 5 pm'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Save changes'), findsOneWidget);
    });

    testWidgets('a wrong phone number is refused in the dialog', (
      tester,
    ) async {
      await _pump(
        tester,
        const LeagueSettingsScreen(),
        role: UserRole.faAdmin,
        chairman: true,
      );
      await tester.scrollUntilVisible(find.text('Office phone'), 200);
      final edits = find.text('Edit');
      // Season, fee, MoMo, then the office phone
      await tester.ensureVisible(edits.at(3));
      await tester.pumpAndSettle();
      await tester.tap(edits.at(3));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'call me');
      await tester.tap(find.text('OK'));
      await tester.pump();
      expect(
        find.text('Write a Ghana number, like 024 123 4567'),
        findsOneWidget,
      );
    });

    testWidgets('other officials see the details with a lock', (tester) async {
      await _pump(
        tester,
        const LeagueSettingsScreen(),
        role: UserRole.faAdmin,
        settings: _filled,
      );
      await tester.scrollUntilVisible(find.text('Office hours'), 200);
      expect(find.text('office@gedfa.org'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
    });
  });
}
