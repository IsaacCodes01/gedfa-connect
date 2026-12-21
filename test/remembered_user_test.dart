import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/remembered_user.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// S3: the phone remembers who was signed in and their role, so the app can
/// open their Home with no internet.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('saves and reads back the same person and role', () async {
    final prefs = await SharedPreferences.getInstance();
    const ama = AppUser(
      uid: 'u1',
      role: UserRole.faAdmin,
      displayName: 'Ama Owusu',
      email: 'ama@example.com',
      isChairman: true,
    );
    await RememberedUser.save(prefs, ama);

    final back = RememberedUser.read(prefs, 'u1');
    expect(back?.role, UserRole.faAdmin);
    expect(back?.displayName, 'Ama Owusu');
    expect(back?.email, 'ama@example.com');
    expect(back?.isChairman, isTrue);
  });

  test('keeps a team admin\'s team', () async {
    final prefs = await SharedPreferences.getInstance();
    await RememberedUser.save(
      prefs,
      const AppUser(uid: 'u2', role: UserRole.teamAdmin, teamId: 'ruf'),
    );
    final back = RememberedUser.read(prefs, 'u2');
    expect(back?.role, UserRole.teamAdmin);
    expect(back?.teamId, 'ruf');
    expect(back?.isChairman, isFalse);
  });

  test('never gives one person another person\'s copy', () async {
    final prefs = await SharedPreferences.getInstance();
    await RememberedUser.save(
      prefs,
      const AppUser(uid: 'u1', role: UserRole.faAdmin),
    );
    expect(RememberedUser.read(prefs, 'someone-else'), isNull);
  });

  test('forgets on log out', () async {
    final prefs = await SharedPreferences.getInstance();
    await RememberedUser.save(
      prefs,
      const AppUser(uid: 'u1', role: UserRole.referee),
    );
    await RememberedUser.forget(prefs);
    expect(RememberedUser.read(prefs, 'u1'), isNull);
  });

  test('a broken copy is ignored, not a crash', () async {
    SharedPreferences.setMockInitialValues({RememberedUser.key: '{oops'});
    final prefs = await SharedPreferences.getInstance();
    expect(RememberedUser.read(prefs, 'u1'), isNull);
  });
}
