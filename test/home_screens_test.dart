import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/app/router.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/dashboard/domain/home_screens.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<String> _titles(String query) => [
  for (final s in searchScreens(query)) s.title,
];

/// The screens the search on the FA's Home finds (Season Stats 2, B).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('part of a word, any capitals; the name before the other words', () {
    expect(_titles('season st').single, 'Season stats');
    expect(_titles('STAT').first, 'Season stats');
    expect(_titles('season').take(3), [
      'Season stats',
      'Season fees',
      'Make the season',
    ]);
    // "Settings" starts with it, "League settings" has it later
    expect(_titles('sett').take(2), ['Settings', 'League settings']);
    expect(_titles('scorers'), ['Season stats']);
    expect(_titles('Whatsapp'), ['Help & contact']);
    expect(_titles('log out'), ['More']);
    expect(_titles('  '), isEmpty);
    expect(_titles('kofi'), isEmpty);
    expect(_titles('e').length, 4);
  });

  test('no two screens have the same name', () {
    final names = {for (final s in faScreens) s.title};
    expect(names.length, faScreens.length);
  });

  test("every one is a real page of the app, in the FA's area", () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        groupPhotoAsksProvider.overrideWith((ref) => Stream.value(const [])),
        sharedPreferencesProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        appUserProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);
    final pages = container.read(routerProvider).configuration;
    for (final s in faScreens) {
      final route = s.route(7);
      expect(route, startsWith(Routes.admin), reason: s.title);
      final match = pages.findMatch(Uri.parse(route));
      expect(match.isError, isFalse, reason: '${s.title}: $route');
      expect(match.pathParameters, isEmpty, reason: '${s.title}: $route');
    }
    expect(
      pages.findMatch(Uri.parse('/admin/more/nowhere')).isError,
      isTrue,
      reason: 'the check itself works',
    );
  });
}
