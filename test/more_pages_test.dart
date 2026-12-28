import 'package:firebase_auth/firebase_auth.dart';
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
import 'package:gedfa_connect/features/settings/data/app_version_provider.dart';
import 'package:gedfa_connect/features/settings/data/data_saver_provider.dart';
import 'package:gedfa_connect/features/settings/presentation/about_screen.dart';
import 'package:gedfa_connect/features/settings/presentation/my_profile_screen.dart';
import 'package:gedfa_connect/features/settings/presentation/settings_screen.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/settings_widgets.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// MS-a (mockup S5): My profile, Settings, About and the Coming soon page,
/// on a small phone and a laptop, light and dark.

const _team = Team(
  id: 'ruf',
  name: 'Royal Unique Football Club of Apam',
  shortName: 'RUF',
  town: 'Apam',
  categories: {Competition.division},
  adminUids: ['u'],
  requestUid: 'req',
);

/// Only what the pages read from the signed-in Firebase user.
class _User implements User {
  @override
  String? get email => 'kwame.mensah@example.com';
  @override
  bool get emailVerified => true;
  @override
  String? get displayName => 'Kwame Mensah';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements AuthRepository {
  _Auth({required this.hasPassword});

  @override
  final bool hasPassword;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<SharedPreferences> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(360, 740),
  Brightness brightness = Brightness.light,
  bool google = false,
  UserRole role = UserRole.teamAdmin,
  _Book? book,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final router = GoRouter(
    initialLocation: Routes.teamMore,
    routes: [
      GoRoute(
        path: Routes.teamMore,
        builder: (_, _) => page,
        routes: [
          GoRoute(
            path: 'profile/email',
            builder: (_, _) => const Text('Change email page'),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appUserProvider.overrideWith(
          (ref) => Stream.value(
            AppUser(
              uid: 'u',
              role: role,
              teamId: role == UserRole.teamAdmin ? 'ruf' : null,
              displayName: 'Kwame Mensah',
              email: 'kwame.mensah@example.com',
            ),
          ),
        ),
        currentUserProvider.overrideWith((ref) => Stream.value(_User())),
        authRepositoryProvider.overrideWithValue(_Auth(hasPassword: !google)),
        appVersionProvider.overrideWith((ref) async => '1.0.0 (12)'),
        phoneBookProvider.overrideWithValue(book ?? _Book()),
        myTeamProvider.overrideWith(
          (ref) => Stream.value(role == UserRole.teamAdmin ? _team : null),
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
  return prefs;
}

class _Book implements PhoneBook {
  final saved = <String>[];

  @override
  Stream<String?> watch(String uid) => Stream.value(null);

  @override
  Future<void> saveMine(String uid, String phone) async =>
      saved.add('$uid $phone');
}

void main() {
  testWidgets("4b2: a referee's phone number, for the FA; a club has none", (
    tester,
  ) async {
    final book = _Book();
    await _pump(
      tester,
      const MyProfileScreen(),
      role: UserRole.referee,
      book: book,
    );
    expect(find.text('Phone, for the FA only'), findsOneWidget);
    expect(find.text('Not added'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '12');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a Ghana number, like 024 123 4567'),
      findsOneWidget,
    );
    expect(book.saved, isEmpty);
    await tester.enterText(find.byType(TextField), '024 123 4567');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(book.saved, ['u +233241234567']);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, const MyProfileScreen());
    expect(find.text('Phone, for the FA only'), findsNothing);
  });

  testWidgets('an FA official adds a phone number too', (tester) async {
    final book = _Book();
    await _pump(
      tester,
      const MyProfileScreen(),
      role: UserRole.faAdmin,
      book: book,
    );
    expect(find.text('Phone, for the FA only'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '024 123 4567');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(book.saved, ['u +233241234567']);
    await tester.pump(const Duration(seconds: 6));
  });

  group('MS-a pages fit', () {
    final pages = <String, Widget>{
      'My profile': const MyProfileScreen(),
      'Settings': const SettingsScreen(),
      'About': const AboutScreen(),
      'Coming soon': const ComingSoonPage(
        title: 'League rules',
        icon: Icons.menu_book_rounded,
        color: AppColors.goldInk,
        message: 'The GEDFA league rules will be published here.',
      ),
    };
    for (final MapEntry(key: name, value: page) in pages.entries) {
      for (final b in Brightness.values) {
        testWidgets('$name, small phone, ${b.name}', (tester) async {
          await _pump(tester, page, brightness: b);
          expect(tester.takeException(), isNull);
        });
      }
      testWidgets('$name, laptop', (tester) async {
        await _pump(tester, page, size: const Size(1280, 900));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('My profile', () {
    testWidgets('banner, chips, confirmed email and Change buttons', (
      tester,
    ) async {
      await _pump(tester, const MyProfileScreen());
      expect(find.text('Kwame Mensah'), findsNWidgets(2)); // banner + card
      expect(find.text('TEAM ADMIN'), findsOneWidget);
      expect(find.text('Royal Unique Football Club of Apam'), findsOneWidget);
      expect(find.text('Confirmed'), findsOneWidget);
      expect(find.text('Change'), findsNWidgets(2));
      expect(find.byIcon(Icons.edit_rounded), findsNothing); // no pencil
    });

    testWidgets('Edit turns the name into a field with Cancel and Save', (
      tester,
    ) async {
      await _pump(tester, const MyProfileScreen());
      await tester.tap(find.text('Edit'));
      await tester.pump();
      expect(find.byType(TextFormField), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(find.byType(TextFormField), findsNothing);
    });

    testWidgets('Google sign-in: no Change, the Google note', (tester) async {
      await _pump(tester, const MyProfileScreen(), google: true);
      expect(find.text('Change'), findsNothing);
      expect(
        find.text(
          'You sign in with Google, so Google manages your email '
          'and password.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('delete box: why it cannot be done here, button off', (
      tester,
    ) async {
      await _pump(tester, const MyProfileScreen());
      await tester.scrollUntilVisible(
        find.byType(OutlinedButton),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining("so you can't delete", findRichText: true),
        findsOneWidget,
      );
      final button = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('a referee sees the district chip', (tester) async {
      await _pump(tester, const MyProfileScreen(), role: UserRole.referee);
      expect(find.text('REFEREE'), findsOneWidget);
      expect(find.text('Gomoa East DFA'), findsOneWidget);
    });
  });

  group('Settings', () {
    testWidgets('a look card picks the look; the tick moves', (tester) async {
      final prefs = await _pump(tester, const SettingsScreen());
      expect(find.byIcon(Icons.check_rounded), findsOneWidget); // System
      await tester.tap(find.widgetWithText(LookCard, 'Dark'));
      await tester.pump();
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(scope.read(themeModeProvider), ThemeMode.dark);
      expect(prefs.getKeys(), isNotEmpty);
    });

    testWidgets('data saver switch changes the preview line', (tester) async {
      await _pump(tester, const SettingsScreen());
      expect(find.text('Lists show photos'), findsOneWidget);
      await tester.tap(find.byType(Switch).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Lists show initials'), findsOneWidget);
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      );
      expect(scope.read(dataSaverProvider), isTrue);
    });

    testWidgets('notifications: gold band, three switches off', (tester) async {
      await _pump(tester, const SettingsScreen());
      await tester.scrollUntilVisible(
        find.text('FA announcements'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Phone alerts are coming before the pilot'),
        findsOneWidget,
      );
      final off = tester
          .widgetList<Switch>(find.byType(Switch))
          .where((s) => s.onChanged == null);
      expect(off.length, 3);
    });
  });

  group('About', () {
    testWidgets('name, version, season, licences, IQOLabs', (tester) async {
      await _pump(tester, const AboutScreen());
      expect(find.text('Gedfa Connect'), findsOneWidget);
      expect(find.text('Version 1.0.0 (12)'), findsOneWidget);
      expect(find.text('Gomoa East, Central Region'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byType(PoweredBySignature),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Licences'), findsOneWidget);
      expect(find.text('POWERED BY'), findsOneWidget);
      expect(find.bySemanticsLabel('Ghana flag'), findsOneWidget);
    });

    test('the version shows its build number', () {
      expect(versionLabel('1.0.0', '12'), '1.0.0 (12)');
      expect(versionLabel('1.0.0', ''), '1.0.0');
    });
  });

  group('Coming soon', () {
    testWidgets('Back to More closes the page', (tester) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openComingSoon(
                context,
                title: 'League rules',
                icon: Icons.menu_book_rounded,
                color: AppColors.goldInk,
                message: 'Soon.',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('COMING SOON'), findsOneWidget);
      expect(find.text("We'll tell you"), findsOneWidget);
      await tester.tap(find.text('Back to More'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('COMING SOON'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });
}
