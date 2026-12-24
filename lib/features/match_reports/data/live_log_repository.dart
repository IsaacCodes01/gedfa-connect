import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';

/// `liveLogs/{fixtureId}` (4a2): read by the FA and the match's officials,
/// written by the 4th official (or the commissioner), one entry per save.
class LiveLogRepository {
  LiveLogRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _ref(String fixtureId) =>
      _db.doc(FirestorePaths.liveLog(fixtureId));

  /// Null while nobody has logged anything.
  Stream<LiveLog?> watch(String fixtureId) =>
      _ref(fixtureId).snapshots().map((snap) {
        final data = snap.data();
        if (data == null) return null;
        final second = data['secondHalfAt'];
        return LiveLog.fromMap({
          ...data,
          'secondHalfAt': second is Timestamp ? second.toDate() : null,
        });
      });

  /// Saves the one entry [key] of [log] (an event's ID, or
  /// [LiveLog.periodKey]); an event that isn't in [log] is removed.
  ///
  /// No time limit: with no signal Firestore keeps it and sends it later,
  /// and this only finishes when GEDFA has it, or refused it.
  Future<void> save(
    String fixtureId, {
    required LiveLog log,
    required String key,
    required String by,
  }) {
    final head = <String, dynamic>{
      'fixtureId': fixtureId,
      'changed': key,
      'by': by,
      'byName': log.byName,
      'place': log.place.name,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (key == LiveLog.periodKey) {
      final second = log.secondHalfAt;
      head.addAll({
        'addedTime': {
          for (final e in log.addedTime.entries) '${e.key}': e.value,
        },
        'stage': log.stage.name,
        if (second != null) 'secondHalfAt': Timestamp.fromDate(second),
      });
      return _ref(fixtureId).set(head, SetOptions(mergeFields: [...head.keys]));
    }
    final event = log.events[int.parse(key)];
    return _ref(fixtureId).set(
      {
        ...head,
        'events': {key: event?.toMap() ?? FieldValue.delete()},
      },
      // The whole event is replaced (an assist taken off is gone); the
      // other events are left alone
      SetOptions(
        mergeFields: [
          ...head.keys,
          FieldPath(['events', key]),
        ],
      ),
    );
  }
}

final liveLogRepositoryProvider = Provider<LiveLogRepository>(
  (ref) => LiveLogRepository(sessionFirestore(ref)),
);

/// One match's live log, as GEDFA has it.
final liveLogProvider = StreamProvider.family<LiveLog?, String>(
  (ref, fixtureId) => ref.watch(liveLogRepositoryProvider).watch(fixtureId),
);
