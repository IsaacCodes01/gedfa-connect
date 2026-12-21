import 'dart:convert';

import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// S3 (Isaac, 20 Dec 2026): the phone remembers who was signed in last and
/// their role (FA, team, referee), so the app can open their Home even with
/// no internet. Like a note on the fridge: the real record is in Firestore
/// (`users/{uid}`); this copy only gets you through the door while it loads.
///
/// Kept in shared preferences, like `introSeen`. Saved each time the real
/// record arrives, forgotten when you log out. The rules still check every
/// read and write, so an old copy can never give anyone more than they have.
class RememberedUser {
  const RememberedUser._();

  static const key = 'rememberedUser';

  /// The copy for [uid], or null when there is none (or it belongs to
  /// someone else who used this phone before).
  static AppUser? read(SharedPreferences prefs, String uid) {
    final saved = prefs.getString(key);
    if (saved == null) return null;
    try {
      final data = jsonDecode(saved) as Map<String, dynamic>;
      if (data['uid'] != uid) return null;
      return AppUser.fromMap(uid, data);
    } catch (_) {
      return null; // an old or broken copy: ignore it
    }
  }

  /// Keep [user] on the phone. Only writes when something changed.
  static Future<void> save(SharedPreferences prefs, AppUser user) async {
    final text = jsonEncode({'uid': user.uid, ...user.toMap()});
    if (prefs.getString(key) == text) return;
    await prefs.setString(key, text);
  }

  static Future<void> forget(SharedPreferences prefs) async {
    if (prefs.containsKey(key)) await prefs.remove(key);
  }
}
