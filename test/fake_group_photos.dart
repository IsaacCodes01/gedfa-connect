import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_draft.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/group_photos/domain/group_photo.dart';

/// GEDFA's side of the group photos (4d7), for tests: with a signal that
/// can go ([error] = 'unavailable') or a "no" ('permission-denied').
class FakeGroupPhotos implements GroupPhotoRepository {
  FakeGroupPhotos([this.asks = const [], this.photos = const []]);

  List<GroupPhotoAsk> asks;

  /// Who sent each: true = the commissioner.
  List<GroupPhoto> photos;
  String? error;
  bool listFails = false;
  DateTime now = DateTime(2027, 1, 9, 17, 41);
  final uploads = <String>[];
  final _changes = StreamController<void>.broadcast();

  void change(void Function() what) {
    what();
    _changes.add(null);
  }

  Stream<T> _live<T>(T Function() read) async* {
    if (listFails) throw StateError('permission-denied');
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  @override
  Stream<List<GroupPhotoAsk>> watchFor(AppUser user, String season) => _live(
    () => [
      for (final a in asks)
        if (user.role == UserRole.faAdmin ||
            a.commissionerId == user.uid ||
            a.teamId == user.teamId)
          a,
    ],
  );

  @override
  Stream<List<GroupPhoto>> watchPhotos(String askId, AppUser user) => _live(
    () => [
      for (final p in photos)
        if (user.role == UserRole.faAdmin ||
            p.byCommissioner == (user.role != UserRole.teamAdmin))
          p,
    ],
  );

  @override
  Future<String> upload(String askId, String uid, GroupPhotoDraft draft) async {
    if (error case final code?) {
      throw FirebaseException(plugin: 'storage', code: code);
    }
    uploads.add('$askId/$uid-${draft.id}');
    return 'https://x/${draft.id}.jpg';
  }

  @override
  Future<void> send(
    GroupPhotoAsk ask,
    GroupPhotoDraft draft, {
    required String by,
    required String byName,
  }) async {
    change(() {
      photos = [
        ...photos,
        GroupPhoto(
          id: draft.id,
          url: draft.url!,
          playerIds: draft.playerIds,
          byName: byName,
          byCommissioner: ask.commissionerId == by,
          takenAt: draft.takenAt,
          fromGallery: draft.fromGallery,
          sentAt: now,
        ),
      ];
      asks = [
        for (final a in asks)
          a.id != ask.id
              ? a
              : GroupPhotoAsk(
                  fixtureId: a.fixtureId,
                  teamId: a.teamId,
                  commissionerId: a.commissionerId,
                  commissionerName: a.commissionerName,
                  players: a.players,
                  sent: {...a.sent, ...draft.playerIds},
                  sentAt: now,
                ),
      ];
    });
  }
}
