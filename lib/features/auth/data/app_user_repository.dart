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
