import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/notifications/data/notification_writer.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';

const _timeout = Duration(seconds: 15);

/// The ground's name changed on the team: its copy for the commissioner
/// changes in the same batch (4d4). What the club said stays as it is.
void renameGroundInBatch(
  FirebaseFirestore db,
  WriteBatch batch, {
  required String teamId,
  required String name,
  required String by,
}) => batch.set(
  db.doc(FirestorePaths.homeGround(teamId)),
  HomeGroundRepository.data(const HomeGround(), name: name, by: by),
  SetOptions(merge: true),
);

/// `homeGrounds/{teamId}` (4d2). Its own place, not on the team: a match
/// commissioner may read it, and may not read teams.
class HomeGroundRepository {
  HomeGroundRepository(this._db);

  final FirebaseFirestore _db;

  Stream<HomeGround?> watch(String teamId) => _db
      .doc(FirestorePaths.homeGround(teamId))
      .snapshots()
      .map((doc) => HomeGround.fromMap(doc.data()));

  /// [name] = the ground's name exactly as it is on the team after this
  /// save: the rules check that they are the same.
  static Map<String, Object> data(
    HomeGround ground, {
    required String name,
    required String by,
  }) => {
    ...ground.toMap(),
    if (name.isNotEmpty) 'ground': name,
    'updatedBy': by,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  /// The club: its ground's facts, and the ground's name and directions on
  /// the team when they changed ([teamChanges]), with a note in the FA's
  /// bell. One batch: all of it or nothing.
  Future<void> saveByTeam({
    required String teamId,
    required String teamName,
    required HomeGround ground,
    required String groundName,
    required Map<String, dynamic> teamChanges,
    required String by,
  }) {
    final batch = _db.batch()
      ..set(
        _db.doc(FirestorePaths.homeGround(teamId)),
        data(ground, name: groundName, by: by),
      );
    if (teamChanges.isNotEmpty) {
      batch.update(_db.doc(FirestorePaths.team(teamId)), {
        ...teamChanges,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    NotificationWriter(_db).forFaInBatch(
      batch,
      kind: NotificationKind.teamUpdated,
      teamId: teamId,
      teamName: teamName,
      name: 'home ground',
    );
    return batch.commit().timeout(_timeout);
  }

  /// The FA changes the facts for a club. The ground's name goes through
  /// Correct details, which tells the club why.
  Future<void> saveByFa({
    required String teamId,
    required HomeGround ground,
    required String groundName,
    required String by,
  }) => _db
      .doc(FirestorePaths.homeGround(teamId))
      .set(data(ground, name: groundName, by: by))
      .timeout(_timeout);
}

final homeGroundRepositoryProvider = Provider<HomeGroundRepository>(
  (ref) => HomeGroundRepository(sessionFirestore(ref)),
);

/// Any club's home ground, live; null = nothing filled in.
final homeGroundProvider = StreamProvider.family<HomeGround?, String>(
  (ref, teamId) => ref.watch(homeGroundRepositoryProvider).watch(teamId),
);

/// The signed-in team admin's own.
final myHomeGroundProvider = StreamProvider<HomeGround?>((ref) async* {
  final teamId = (await ref.watch(appUserProvider.future))?.teamId;
  if (teamId == null || teamId.isEmpty) {
    yield null;
    return;
  }
  yield* ref.watch(homeGroundRepositoryProvider).watch(teamId);
});

/// When "Not now" was tapped on the Home reminder, on this phone.
class HomeGroundHiddenNotifier extends Notifier<DateTime?> {
  static const _key = 'homeGroundHiddenAt';

  @override
  DateTime? build() {
    final at = ref.watch(sharedPreferencesProvider).getInt(_key);
    return at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
  }

  void hide(DateTime now) {
    ref
        .read(sharedPreferencesProvider)
        .setInt(_key, now.millisecondsSinceEpoch);
    state = now;
  }
}

final homeGroundHiddenProvider =
    NotifierProvider<HomeGroundHiddenNotifier, DateTime?>(
      HomeGroundHiddenNotifier.new,
    );
