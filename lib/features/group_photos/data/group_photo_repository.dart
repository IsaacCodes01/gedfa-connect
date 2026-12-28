import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/domain/app_user.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_draft.dart';
import 'package:gedfa_connect/features/group_photos/domain/group_photo.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/player_checks/domain/player_check.dart';

/// The group photos when a face doesn't match (4d7).
class GroupPhotoRepository {
  GroupPhotoRepository(this._db, this._storage);

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> _ask(String id) =>
      _db.doc(FirestorePaths.groupPhoto(id));

  /// Written with one player's check, in its batch ([PlayerCheckRepository]
  /// does): "Doesn't match" asks for a photo, any other answer takes the
  /// player out again.
  static Map<String, dynamic> askWrite({
    required Fixture fixture,
    required CheckLine line,
    required CheckResult result,
    required String by,
    required String byName,
  }) => {
    'fixtureId': fixture.id,
    'teamId': line.teamId,
    'season': fixture.season,
    'commissionerId': by,
    'commissionerName': byName,
    'players': {
      line.playerId: result == CheckResult.mismatch
          ? {
              'name': line.name,
              'number': ?line.number,
              'code': ?line.code,
              'at': FieldValue.serverTimestamp(),
            }
          : FieldValue.delete(),
    },
    'updatedAt': FieldValue.serverTimestamp(),
  };

  /// The ones [user] may see this season: all for the FA, a club its own
  /// players', a commissioner those they asked for.
  Stream<List<GroupPhotoAsk>> watchFor(AppUser user, String season) {
    var asks = _db
        .collection(FirestorePaths.groupPhotos)
        .where('season', isEqualTo: season);
    switch (user.role) {
      case UserRole.faAdmin:
        break;
      case UserRole.referee:
        asks = asks.where('commissionerId', isEqualTo: user.uid);
      case UserRole.teamAdmin when user.teamId != null:
        asks = asks.where('teamId', isEqualTo: user.teamId);
      case _:
        return Stream.value(const []);
    }
    return asks.snapshots().map(
      (s) => [for (final d in s.docs) askFrom(d.data())],
    );
  }

  /// The photos of one request: every one for the FA, else one's own.
  Stream<List<GroupPhoto>> watchPhotos(String askId, AppUser user) {
    Query<Map<String, dynamic>> photos = _ask(askId).collection('photos');
    if (user.role != UserRole.faAdmin) {
      photos = photos.where('by', isEqualTo: user.uid);
    }
    return photos.snapshots().map(
      (s) =>
          [for (final d in s.docs) _photoFrom(d.id, d.data())]
            ..sort((a, b) => a.id.compareTo(b.id)),
    );
  }

  Future<String> upload(String askId, String uid, GroupPhotoDraft draft) async {
    final file = _storage.ref(StoragePaths.groupPhoto(askId, uid, draft.id));
    try {
      await file
          .putData(draft.photo, SettableMetadata(contentType: 'image/jpeg'))
          .timeout(const Duration(seconds: 90));
    } on FirebaseException catch (e) {
      // There already: the answer got lost on the way. Else its link fails
      if (e.code != 'unauthorized') rethrow;
    }
    return file.getDownloadURL();
  }

  /// The photo, and that these players no longer wait: both or neither.
  Future<void> send(
    GroupPhotoAsk ask,
    GroupPhotoDraft draft, {
    required String by,
    required String byName,
  }) {
    final doc = _ask(ask.id);
    final batch = _db.batch()
      ..set(doc.collection('photos').doc(draft.id), {
        'url': draft.url,
        'playerIds': draft.playerIds,
        'by': by,
        'byName': byName,
        'side': ask.commissionerId == by ? 'commissioner' : 'team',
        'takenAt': Timestamp.fromDate(draft.takenAt),
        'gallery': draft.fromGallery,
        'sentAt': FieldValue.serverTimestamp(),
      })
      ..update(doc, {
        'sent': FieldValue.arrayUnion(draft.playerIds),
        'sentAt': FieldValue.serverTimestamp(),
        'lastPhoto': draft.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    return batch.commit();
  }

  static GroupPhotoAsk askFrom(Map<String, dynamic> m) => GroupPhotoAsk(
    fixtureId: m['fixtureId'] as String? ?? '',
    teamId: m['teamId'] as String? ?? '',
    commissionerId: m['commissionerId'] as String? ?? '',
    commissionerName: m['commissionerName'] as String? ?? '',
    players: [
      if (m['players'] case final Map players)
        for (final e in players.entries)
          if (e.value case final Map p)
            AskedPlayer(
              id: '${e.key}',
              name: p['name'] as String? ?? 'Player',
              number: p['number'] as int?,
              code: p['code'] as String?,
              at: (p['at'] as Timestamp?)?.toDate(),
            ),
    ]..sort((a, b) => (a.number ?? 1000).compareTo(b.number ?? 1000)),
    sent: {...(m['sent'] as List? ?? const []).cast<String>()},
    sentAt: (m['sentAt'] as Timestamp?)?.toDate(),
  );

  static GroupPhoto _photoFrom(String id, Map<String, dynamic> m) => GroupPhoto(
    id: id,
    url: m['url'] as String? ?? '',
    playerIds: (m['playerIds'] as List? ?? const []).cast<String>(),
    byName: m['byName'] as String? ?? '',
    byCommissioner: m['side'] == 'commissioner',
    takenAt: (m['takenAt'] as Timestamp?)?.toDate() ?? DateTime(2000),
    fromGallery: m['gallery'] == true,
    sentAt: (m['sentAt'] as Timestamp?)?.toDate(),
  );
}

final groupPhotoRepositoryProvider = Provider<GroupPhotoRepository>(
  (ref) =>
      GroupPhotoRepository(sessionFirestore(ref), FirebaseStorage.instance),
);

/// The requests I may see this season.
final groupPhotoAsksProvider = StreamProvider<List<GroupPhotoAsk>>((ref) {
  final user = ref.watch(appUserProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(groupPhotoRepositoryProvider).watchFor(user, Season.current);
});

/// The ones that ask **me** for a photo: the club, or the commissioner.
final myGroupPhotoAsksProvider = Provider<List<GroupPhotoAsk>>((ref) {
  final user = ref.watch(appUserProvider).value;
  return [
    for (final a in ref.watch(groupPhotoAsksProvider).value ?? const [])
      if (a.commissionerId == user?.uid || a.teamId == user?.teamId) a,
  ];
});

/// The photos of one request that I may open.
final groupPhotosProvider = StreamProvider.family<List<GroupPhoto>, String>((
  ref,
  askId,
) {
  final user = ref.watch(appUserProvider).value;
  if (user == null) return Stream.value(const []);
  return ref.watch(groupPhotoRepositoryProvider).watchPhotos(askId, user);
});

/// "commissioner", or "referee" when the match has none (4d8).
final photoAskerProvider = Provider.autoDispose.family<String, GroupPhotoAsk>(
  (ref, ask) =>
      ref
              .watch(matchOfficialsProvider(ask.fixtureId))
              .value
              ?.placeOf(ask.commissionerId) ==
          OfficialPlace.referee
      ? 'referee'
      : 'commissioner',
);

/// What I still owe, and (the FA) what is late.
final myPhotoDutiesProvider = Provider<List<PhotoDuty>>(
  (ref) => PhotoDuty.of(
    ref.watch(myGroupPhotoAsksProvider),
    ref.watch(seasonFixturesProvider).value ?? const [],
  ),
);

final latePhotosProvider = Provider<List<PhotoDuty>>((ref) {
  final role = ref.watch(appUserProvider.select((a) => a.value?.role));
  if (role != UserRole.faAdmin) return const [];
  final now = ref.watch(minuteProvider);
  return [
    for (final d in PhotoDuty.of(
      ref.watch(groupPhotoAsksProvider).value ?? const [],
      ref.watch(seasonFixturesProvider).value ?? const [],
    ))
      if (d.isLate(now)) d,
  ];
});

/// Sends the photos of one request that wait on this phone, one by one,
/// and again when the signal is back. A photo leaves the phone only when
/// GEDFA has confirmed it. True = GEDFA refused one.
class GroupPhotoSender extends Notifier<bool> {
  GroupPhotoSender(this.askId);

  final String askId;
  bool _sending = false;
  Timer? _later;

  @override
  bool build() {
    ref.watch(appUserProvider.select((a) => a.value?.uid));
    _sending = false;
    ref.onDispose(() => _later?.cancel());
    ref.listen(isOnlineProvider, (_, next) {
      if ((next.value ?? false) && !state) send();
    });
    // The request arrived, or the commissioner corrected it
    ref.listen(groupPhotoAsksProvider, (_, next) {
      if (next.hasValue && !state) send();
    });
    ref.listen(groupPhotosProvider(askId), (_, next) => _look(next.value));
    scheduleMicrotask(send);
    return false;
  }

  GroupPhotoDrafts get _drafts =>
      ref.read(groupPhotoDraftsProvider(askId).notifier);

  /// GEDFA has them: nothing is left on this phone.
  void _look(List<GroupPhoto>? there) {
    for (final d in ref.read(groupPhotoDraftsProvider(askId))) {
      if (there?.any((p) => p.id == d.id && p.sentAt != null) ?? false) {
        _drafts.remove(d.id);
      }
    }
  }

  Future<void> send() async {
    if (_sending || !ref.mounted) return;
    _later?.cancel();
    final user = ref.read(appUserProvider).value;
    if (user == null || ref.read(groupPhotoDraftsProvider(askId)).isEmpty) {
      return;
    }
    _sending = true;
    state = false;
    try {
      final asks = await ref.read(groupPhotoAsksProvider.future);
      if (!ref.mounted) return;
      final there = await ref.read(groupPhotosProvider(askId).future);
      if (!ref.mounted) return;
      _look(there);
      final ask = asks.where((a) => a.id == askId).firstOrNull;
      if (ask == null) return;
      for (var draft in [...ref.read(groupPhotoDraftsProvider(askId))]) {
        // In Firestore's own queue already: [_look] waits for it
        if (there.any((p) => p.id == draft.id)) continue;
        // The commissioner corrected the check in the meantime
        final still = [
          for (final id in draft.playerIds)
            if (ask.players.any((p) => p.id == id)) id,
        ];
        if (still.isEmpty) {
          await _drafts.remove(draft.id);
          if (!ref.mounted) return;
          continue;
        }
        draft = draft.copyWith(playerIds: still);
        final repository = ref.read(groupPhotoRepositoryProvider);
        if (draft.url == null) {
          final url = await repository.upload(askId, user.uid, draft);
          if (!ref.mounted) return;
          // Kept, so it is never uploaded twice
          await _drafts.save(draft = draft.copyWith(url: url));
          if (!ref.mounted) return;
        }
        await repository.send(
          ask,
          draft,
          by: user.uid,
          byName:
              user.displayName ??
              (ask.commissionerId == user.uid ? 'Commissioner' : 'Team admin'),
        );
        if (!ref.mounted) return;
      }
      _look(ref.read(groupPhotosProvider(askId)).value);
    } on TimeoutException {
      _again();
    } on FirebaseException catch (e) {
      if (!ref.mounted) return;
      if (const {
        'unauthorized',
        'unauthenticated',
        'permission-denied',
        'object-not-found',
      }.contains(e.code)) {
        state = true;
      } else {
        _again();
      }
    } catch (_) {
      if (ref.mounted) state = true;
    } finally {
      _sending = false;
    }
  }

  /// A weak signal.
  void _again() {
    if (!ref.mounted) return;
    _later?.cancel();
    _later = Timer(const Duration(seconds: 30), send);
  }
}

final groupPhotoSenderProvider =
    NotifierProvider.family<GroupPhotoSender, bool, String>(
      GroupPhotoSender.new,
    );

/// When the app opens: photos still on this phone go out.
final groupPhotoResumeProvider = Provider<void>((ref) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  if (uid == null) return;
  final prefix = GroupPhotoDrafts.prefixFor(uid);
  final asks = {
    for (final key in ref.watch(sharedPreferencesProvider).getKeys())
      if (key.startsWith(prefix) && key.lastIndexOf('_') > prefix.length)
        key.substring(prefix.length, key.lastIndexOf('_')),
  };
  for (final id in asks) {
    ref.listen(groupPhotoSenderProvider(id), (_, _) {}, fireImmediately: true);
  }
});
