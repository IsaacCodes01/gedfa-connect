import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/utils/team_name_key.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/notifications/data/notification_writer.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';

const _timeout = Duration(seconds: 15);
const _uploadTimeout = Duration(seconds: 60);

class TeamRequestRepository {
  TeamRequestRepository(this._db, this._storage);

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> _requestRef(String uid) =>
      _db.doc(FirestorePaths.teamRequest(uid));

  DocumentReference<Map<String, dynamic>> _nameRef(String key) =>
      _db.doc(FirestorePaths.teamName(key));

  Stream<TeamRequest?> watch(String uid) {
    return _requestRef(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) return null;
      return TeamRequest.fromMap(snapshot.id, data);
    });
  }

  /// Every team request in the district, live. FA admins only (rules).
  /// Sorting happens in the app, so Firestore needs no extra index.
  Stream<List<TeamRequest>> watchAll() {
    return _db.collection(FirestorePaths.teamRequests).snapshots().map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              TeamRequest.fromMap(doc.id, doc.data()),
          ],
        );
  }

  /// True if [teamName]'s reservation exists and belongs to [uid].
  /// The FA checks this before approving.
  Future<bool> holdsName(String teamName, {required String uid}) async {
    final snapshot =
        await _nameRef(teamNameKey(teamName)).get().timeout(_timeout);
    return snapshot.exists && snapshot.data()?['uid'] == uid;
  }

  // ---------- FA review (2.2) ----------

  /// FA approves [request]. In ONE batch (all or nothing):
  /// 1. the request becomes 'approved' and remembers its team ID,
  /// 2. the team is created from the request's details,
  /// 3. the club's account becomes the team's admin,
  /// 4. the club's season fee gets the team ID,
  /// 5. what it said about its ground goes to `homeGrounds` (4d2).
  /// The team ID is the reserved team-name key, e.g. 'gomoa-united-fc'.
  Future<String> approve(TeamRequest request, {required String faUid}) async {
    final teamId = teamNameKey(request.teamName);
    final details = request.toEditableMap();
    final teamName = details['teamName'] as String;

    final batch = _db.batch()
      ..update(_requestRef(request.uid), {
        'status': ApprovalStatus.approved.name,
        'teamId': teamId,
        'reviewedBy': faUid,
        'reviewedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(_db.doc(FirestorePaths.team(teamId)), {
        'name': teamName,
        'nameLower': teamName.toLowerCase(),
        'nameKey': teamId,
        // Copied as they are from the request
        for (final key in const [
          'shortName',
          'town',
          'homeGround',
          'homeGroundDirections',
          'yearFounded',
          'email',
          'logoUrl',
          'categories',
          'clubStatus',
          'licenceUrl',
          'licenceType',
          'kits',
          'juvenileKits',
          'colours',
          'officials',
        ])
          key: details[key],
        // The juvenile side's own name (JSb). Left out for "B": the rules
        // and the app then show the club's name with " B".
        'juvenileName': ?details['juvenileName'],
        'juvenileShortName': ?details['juvenileShortName'],
        // The juvenile age groups it ticked (HT3)
        'juvenileCategories': ?details['juvenileCategories'],
        'adminUids': [request.uid],
        'requestUid': request.uid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(_db.doc(FirestorePaths.user(request.uid)), {
        'role': 'teamAdmin',
        'teamId': teamId,
        'createdBy': faUid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    // What the club said its ground has (4d2), with the ground's name (4d4)
    batch.set(
      _db.doc(FirestorePaths.homeGround(teamId)),
      HomeGroundRepository.data(
        request.homeGroundDetails ?? const HomeGround(),
        name: details['homeGround'] as String,
        by: faUid,
      ),
    );
    // The club's season fee now belongs to the team too (2.13c). The
    // rules only approve a request whose fee has been started.
    batch.set(
      _db.doc(FirestorePaths.fee(Season.current, request.uid)),
      {'teamId': teamId, 'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
    // The new team's bell: "Gomoa United FC approved"
    NotificationWriter(_db).forTeamInBatch(
      batch,
      kind: NotificationKind.teamApproved,
      teamId: teamId,
      teamName: teamName,
      name: teamName,
    );

    await batch.commit().timeout(_timeout);
    return teamId;
  }

  /// FA rejects a request with a reason the club will see.
  Future<void> reject(
    String uid, {
    required String reason,
    required String faUid,
  }) {
    return _requestRef(uid).update({
      'status': ApprovalStatus.rejected.name,
      'rejectionReason': reason.trim(),
      'reviewedBy': faUid,
      'reviewedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }).timeout(_timeout);
  }

  Future<bool> isNameAvailable(String teamName, {required String uid}) async {
    final snapshot =
        await _nameRef(teamNameKey(teamName)).get().timeout(_timeout);
    if (!snapshot.exists) return true;
    return snapshot.data()?['uid'] == uid;
  }

  Future<String> uploadLogo({
    required String uid,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final ref = _storage.ref(StoragePaths.teamRequestLogo(uid));
    await ref
        .putData(bytes, SettableMetadata(contentType: contentType))
        .timeout(_uploadTimeout);
    return ref.getDownloadURL();
  }

  /// Uploads the new club's letter or the licence (2.13).
  /// [fileName] is 'letter.pdf', 'licence.pdf' or 'licence.jpg'.
  Future<String> uploadFile({
    required String uid,
    required String fileName,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final ref = _storage.ref(StoragePaths.teamRequestFile(uid, fileName));
    await ref
        .putData(bytes, SettableMetadata(contentType: contentType))
        .timeout(_uploadTimeout);
    return ref.getDownloadURL();
  }

  /// Uploads one kit photo (2.13b), e.g.
  /// `kits/division-home-shirt-1730000000000.jpg`. Every photo gets a new
  /// name, so phones never show an old cached picture.
  Future<String> uploadKitPhoto({
    required String uid,
    required String set,
    required String slot,
    required String part,
    required Uint8List bytes,
  }) async {
    final name = '$set-$slot-$part-${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = _storage.ref(StoragePaths.teamRequestKitPhoto(uid, name));
    await ref
        .putData(bytes, SettableMetadata(contentType: 'image/jpeg'))
        .timeout(_uploadTimeout);
    return ref.getDownloadURL();
  }

  Map<String, dynamic> _buildData(TeamRequest request) {
    return {
      ...request.toEditableMap(),
      'teamNameLower': request.teamName.trim().toLowerCase(),
      'nameKey': teamNameKey(request.teamName),
      // The juvenile side's own name is reserved under this key (JSb)
      'juvenileNameKey': _juvenileKey(request),
      'agreedToRules': true,
      // The season this registration is for (its fee must be started
      // before the FA can approve, 2.13c)
      'season': Season.current,
      'status': ApprovalStatus.pending.name,
      'rejectionReason': null,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// The reservation key of the juvenile side's own name, or null for "B".
  static String? _juvenileKey(TeamRequest request) =>
      request.hasOwnJuvenileName ? teamNameKey(request.juvenileName!) : null;

  /// Checked BEFORE the batch, so the club gets a clear message (the
  /// rules refuse it too).
  Future<void> _checkJuvenileName(TeamRequest request) async {
    if (_juvenileKey(request) == null) return;
    if (!await isNameAvailable(request.juvenileName!, uid: request.uid)) {
      throw const JuvenileNameTakenException();
    }
  }

  Map<String, dynamic> _reservation(String uid) => {
        'uid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      };

  /// [alsoInBatch] adds more writes to the same batch, e.g. the first
  /// payment (2.13c), so they all arrive together or not at all.
  Future<void> create(
    TeamRequest request, {
    void Function(WriteBatch batch)? alsoInBatch,
  }) async {
    final uid = request.uid;
    if (!await isNameAvailable(request.teamName, uid: uid)) {
      throw const TeamNameTakenException();
    }
    await _checkJuvenileName(request);

    final key = teamNameKey(request.teamName);
    final juvenileKey = _juvenileKey(request);
    final batch = _db.batch()
      ..set(_requestRef(uid), {
        ..._buildData(request),
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..set(_nameRef(key), _reservation(uid));
    if (juvenileKey != null) {
      batch.set(_nameRef(juvenileKey), _reservation(uid));
    }
    // The FA's bell: "New team request: Afransi Stars"
    NotificationWriter(_db).forFaInBatch(
      batch,
      kind: NotificationKind.teamRequest,
      teamId: uid,
      teamName: request.teamName.trim(),
      name: request.teamName.trim(),
    );
    alsoInBatch?.call(batch);

    await batch.commit().timeout(_timeout);
  }

  /// [previousJuvenileNameKey]: the juvenile name the request held
  /// before (null for "B"). A new one is reserved and the old one freed
  /// in the same batch.
  Future<void> update(
    TeamRequest request, {
    required String previousNameKey,
    String? previousJuvenileNameKey,
    void Function(WriteBatch batch)? alsoInBatch,
  }) async {
    final uid = request.uid;
    final key = teamNameKey(request.teamName);
    final renamed = key != previousNameKey;
    final juvenileKey = _juvenileKey(request);
    final juvenileRenamed = juvenileKey != previousJuvenileNameKey;

    if (renamed && !await isNameAvailable(request.teamName, uid: uid)) {
      throw const TeamNameTakenException();
    }
    if (juvenileRenamed) await _checkJuvenileName(request);

    final batch = _db.batch()..update(_requestRef(uid), _buildData(request));
    // Names given up are freed, unless the club or its juvenile side
    // still uses them (a name may move from one to the other)
    final kept = {key, ?juvenileKey};
    if (renamed && !kept.contains(previousNameKey)) {
      batch.delete(_nameRef(previousNameKey));
    }
    if (juvenileRenamed &&
        previousJuvenileNameKey != null &&
        !kept.contains(previousJuvenileNameKey)) {
      batch.delete(_nameRef(previousJuvenileNameKey));
    }
    final held = {previousNameKey, ?previousJuvenileNameKey};
    if (!held.contains(key)) batch.set(_nameRef(key), _reservation(uid));
    if (juvenileKey != null && !held.contains(juvenileKey)) {
      batch.set(_nameRef(juvenileKey), _reservation(uid));
    }
    alsoInBatch?.call(batch);

    await batch.commit().timeout(_timeout);
  }
}

final firebaseStorageProvider = Provider<FirebaseStorage>((ref) {
  return FirebaseStorage.instance;
});

final teamRequestRepositoryProvider = Provider<TeamRequestRepository>((ref) {
  return TeamRequestRepository(
    sessionFirestore(ref),
    ref.watch(firebaseStorageProvider),
  );
});

final myTeamRequestProvider = StreamProvider<TeamRequest?>((ref) async* {
  final authUser = await ref.watch(authStateProvider.future);
  if (authUser == null) {
    yield null;
    return;
  }
  yield* ref.watch(teamRequestRepositoryProvider).watch(authUser.uid);
});

/// FA: every team request, live.
final allTeamRequestsProvider = StreamProvider<List<TeamRequest>>((ref) {
  return ref.watch(teamRequestRepositoryProvider).watchAll();
});

/// FA: how many requests are waiting (the gold number on the Teams tab).
final pendingTeamRequestCountProvider = Provider<int>((ref) {
  final requests = ref.watch(allTeamRequestsProvider).value ?? const [];
  return requests
      .where((request) => request.status == ApprovalStatus.pending)
      .length;
});

/// FA: one request by the requester's uid, live.
final teamRequestByUidProvider =
    StreamProvider.family<TeamRequest?, String>((ref, uid) {
  return ref.watch(teamRequestRepositoryProvider).watch(uid);
});

/// FA: does this request still hold its team-name reservation?
/// The key is a record, so the same uid + name reuses the same answer.
final requestHoldsNameProvider =
    FutureProvider.family<bool, ({String uid, String teamName})>((ref, key) {
  return ref
      .watch(teamRequestRepositoryProvider)
      .holdsName(key.teamName, uid: key.uid);
});
