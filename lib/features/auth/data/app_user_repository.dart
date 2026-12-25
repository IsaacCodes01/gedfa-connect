import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/auth/data/remembered_user.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

/// MD-fix (Isaac, 22 Dec 2026): who is signed in (their uid), or null.
/// It changes only when someone signs in or out, not on every token
/// refresh.
final signedInUidProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider.select((a) => a.value?.uid)),
);

/// MD-fix: the database for repositories and live lists. Watching it makes
/// the caller start again whenever someone signs in or out, so a listener
/// the rules refused for the last person (a sheet, a players check) is
/// never reused for the next one: Log out, log in as another role, and
/// every list is fetched afresh with the new person's rights.
FirebaseFirestore sessionFirestore(Ref ref) {
  ref.watch(signedInUidProvider);
  return ref.watch(firestoreProvider);
}

/// Who is signed in and their role. S3 (Isaac, 20 Dec 2026): first the copy
/// the phone remembers ([RememberedUser]), so the app can open your Home
/// with no internet; then the real record from Firestore, which replaces it
/// and is remembered for next time.
final appUserProvider = StreamProvider<AppUser?>((ref) async* {
  final authUser = await ref.watch(authStateProvider.future);
  final prefs = ref.watch(sharedPreferencesProvider);

  if (authUser == null) {
    unawaited(RememberedUser.forget(prefs)); // logged out: forget the copy
    yield null;
    return;
  }

  final remembered = RememberedUser.read(prefs, authUser.uid);
  if (remembered != null) yield remembered;

  final docRef = ref
      .watch(firestoreProvider)
      .doc(FirestorePaths.user(authUser.uid));

  // "No such record" from the phone's own copy only means the phone has
  // never seen it (offline): wait for the server, or you would land on
  // Welcome as if you had no role.
  yield* docRef
      .snapshots()
      .where((s) => s.exists || !s.metadata.isFromCache)
      .map((snapshot) {
        final data = snapshot.data();
        final user = (!snapshot.exists || data == null)
            ? AppUser(uid: authUser.uid, role: null)
            : AppUser.fromMap(snapshot.id, data);
        unawaited(RememberedUser.save(prefs, user));
        return user;
      });
});

/// Phone numbers of referees (4b2): each types their own; the FA calls.
class PhoneBook {
  PhoneBook(this._db);

  final FirebaseFirestore _db;

  Stream<String?> watch(String uid) => _db
      .doc(FirestorePaths.user(uid))
      .snapshots()
      .map((s) => s.data()?['phone'] as String?);

  Future<void> saveMine(String uid, String phone) => _db
      .doc(FirestorePaths.user(uid))
      .update({'phone': phone})
      .timeout(const Duration(seconds: 15));
}

final phoneBookProvider = Provider<PhoneBook>(
  (ref) => PhoneBook(sessionFirestore(ref)),
);

/// The FA: one person's number, or null.
final personPhoneProvider = StreamProvider.family<String?, String>(
  (ref, uid) => ref.watch(phoneBookProvider).watch(uid),
);
