import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/players/data/player_photos.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';

/// Player ID → photo, on Season stats (Season Stats 2, D): only what each
/// role may read already.
///
/// - The FA: every player.
/// - A team: its own players. The others show their initials.
/// - A referee: the photos for the face check (3.6a).
final statsPhotosProvider = Provider<Map<String, String?>>((ref) {
  Map<String, String?> of(List<Player>? players) => {
    for (final p in players ?? const <Player>[]) p.id: p.thumbUrl ?? p.photoUrl,
  };
  return switch (ref.watch(appUserProvider.select((u) => u.value?.role))) {
    UserRole.faAdmin => of(ref.watch(allPlayersProvider).value),
    UserRole.teamAdmin => of(ref.watch(teamPlayersProvider).value),
    UserRole.referee => ref.watch(checkPhotosProvider).value ?? const {},
    null => const {},
  };
});

/// Every photo copy, read once: photos hardly ever change.
final checkPhotosProvider = FutureProvider<Map<String, String?>>((ref) async {
  final copies = await sessionFirestore(
    ref,
  ).collection(FirestorePaths.playerPhotos).get();
  return {
    for (final d in copies.docs)
      d.id: PlayerPhoto.fromMap(d.id, d.data())?.thumbUrl,
  };
});
