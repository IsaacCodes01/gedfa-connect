import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// The signed commissioner's reports (4d4). Only the match's commissioner
/// (or a referee alone, 4d8) writes one, only the FA and that person read it.
class CommissionerReportRepository {
  CommissionerReportRepository(this._db);

  final FirebaseFirestore _db;
  static const _timeout = Duration(seconds: 15);

  DocumentReference<Map<String, dynamic>> _doc(String fixtureId) =>
      _db.doc(FirestorePaths.commissionerReport(fixtureId));

  Stream<SentCommissionerReport?> watch(String fixtureId) =>
      _doc(fixtureId).snapshots().map((s) => sentCommissionerFrom(s.data()));

  /// No time limit: with no signal Firestore keeps it until there is.
  Future<void> send({
    required String fixtureId,
    required String season,
    required CommissionerReport report,
    required DateTime signedAt,
    required String uid,
    required String name,
    required OfficialPlace place,
  }) => _doc(fixtureId).set({
    'fixtureId': fixtureId,
    'season': season,
    'writerId': uid,
    'writerName': name,
    'place': place.name,
    'status': CommissionerStatus.submitted.name,
    ...commissionerBody(report),
    'signedAt': Timestamp.fromDate(signedAt),
    'sentAt': FieldValue.serverTimestamp(),
  });

  // ---------- The FA (4d5) ----------

  /// Every report of the season, the oldest first: the ones to read, and
  /// by their absence the late ones (4d6).
  Stream<List<UnreadReport>> watchSeason(String season) => _db
      .collection(FirestorePaths.commissionerReports)
      .where('season', isEqualTo: season)
      .snapshots()
      .map((s) {
        final now = DateTime.now();
        return [
          for (final d in s.docs)
            (fixtureId: d.id, sent: sentCommissionerFrom(d.data())!),
        ]..sort(
          (a, b) => (a.sent.sentAt ?? now).compareTo(b.sent.sentAt ?? now),
        );
      });

  /// The writer's own reports of the season.
  Stream<List<UnreadReport>> watchMine(String season, String uid) => _db
      .collection(FirestorePaths.commissionerReports)
      .where('season', isEqualTo: season)
      .where('writerId', isEqualTo: uid)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs)
            (fixtureId: d.id, sent: sentCommissionerFrom(d.data())!),
        ],
      );

  /// Read, by another FA official than the writer: then it is closed.
  Future<void> markRead(
    String fixtureId, {
    required String by,
    required String byName,
  }) => _doc(fixtureId)
      .update({
        'status': CommissionerStatus.read.name,
        'readBy': by,
        'readByName': byName,
        'readAt': FieldValue.serverTimestamp(),
      })
      .timeout(_timeout);

  /// Back to the writer, with why; they sign and send it again.
  Future<void> sendBack(
    String fixtureId, {
    required String reason,
    required String by,
  }) => _doc(fixtureId)
      .update({
        'status': CommissionerStatus.returned.name,
        'returnReason': reason,
        'returnedBy': by,
        'returnedAt': FieldValue.serverTimestamp(),
      })
      .timeout(_timeout);
}

/// The answers as GEDFA keeps them: like the draft, but the times are real
/// moments and what belongs to the phone stays there.
Map<String, dynamic> commissionerBody(CommissionerReport r) => {
  ...r.toMap()
    ..remove('savedAt')
    ..remove('signedAt')
    ..remove('signedBy'),
  'times': {
    for (final e in r.times.entries) e.key.name: Timestamp.fromDate(e.value),
  },
  'names': {for (final e in r.names.entries) e.key.name: e.value},
};

SentCommissionerReport? sentCommissionerFrom(Map<String, dynamic>? m) {
  if (m == null) return null;
  DateTime? time(String key) => (m[key] as Timestamp?)?.toDate();
  final report = CommissionerReport.fromMap({
    ...m,
    'signedAt': null,
    'times': {
      for (final e in (m['times'] as Map? ?? const {}).entries)
        if (e.value case final Timestamp at)
          e.key: at.toDate().toIso8601String(),
    },
  })!;
  return SentCommissionerReport(
    report: report,
    status:
        CommissionerStatus.values.asNameMap()[m['status']] ??
        CommissionerStatus.submitted,
    writerName: m['writerName'] as String? ?? '',
    writerId: m['writerId'] as String? ?? '',
    place:
        OfficialPlace.fromString(m['place'] as String?) ??
        OfficialPlace.commissioner,
    signedAt: time('signedAt') ?? DateTime(2000),
    sentAt: time('sentAt'),
    returnReason: m['returnReason'] as String?,
    returnedAt: time('returnedAt'),
    readAt: time('readAt'),
    readByName: m['readByName'] as String?,
  );
}

final commissionerReportRepositoryProvider =
    Provider<CommissionerReportRepository>(
      (ref) => CommissionerReportRepository(sessionFirestore(ref)),
    );

/// One match's sent report: for its commissioner and the FA only.
final sentCommissionerReportProvider =
    StreamProvider.family<SentCommissionerReport?, String>(
      (ref, fixtureId) =>
          ref.watch(commissionerReportRepositoryProvider).watch(fixtureId),
    );

/// Sends a signed draft, as [ReportSender] does the referee's: the phone's
/// copy goes only when GEDFA has confirmed it. True = GEDFA refused it.
class CommissionerSender extends Notifier<bool> {
  CommissionerSender(this.fixtureId);

  final String fixtureId;
  bool _sending = false;

  @override
  bool build() {
    ref.watch(appUserProvider.select((a) => a.value?.uid));
    _sending = false;
    ref.listen(isOnlineProvider, (_, next) {
      if ((next.value ?? false) && !state) send();
    });
    ref.listen(
      sentCommissionerReportProvider(fixtureId),
      (_, next) => _look(next.value),
    );
    scheduleMicrotask(send);
    return false;
  }

  CommissionerReport? get _draft =>
      ref.read(commissionerDraftProvider(fixtureId)).report;

  bool _isMine(SentCommissionerReport? there) {
    final signed = _draft?.signedAt;
    return there != null &&
        signed != null &&
        sameMoment(there.signedAt, signed);
  }

  void _look(SentCommissionerReport? there) {
    if (_isMine(there) && there!.sentAt != null) {
      ref.read(commissionerDraftProvider(fixtureId).notifier).clear();
    }
  }

  Future<void> send() async {
    if (_sending || !ref.mounted) return;
    final draft = _draft;
    final user = ref.read(appUserProvider).value;
    final signed = draft?.signedAt;
    if (draft == null || signed == null || user == null) return;
    _sending = true;
    state = false;
    try {
      final there = await ref.read(
        sentCommissionerReportProvider(fixtureId).future,
      );
      if (!ref.mounted) return;
      if (_isMine(there)) {
        // There already, or still in Firestore's own queue: [_look] waits
        _look(there);
        return;
      }
      final fixture = await ref.read(fixtureProvider(fixtureId).future);
      if (fixture == null || !ref.mounted) return;
      final officials = await ref.read(
        matchOfficialsProvider(fixtureId).future,
      );
      if (!ref.mounted) return;
      await ref
          .read(commissionerReportRepositoryProvider)
          .send(
            fixtureId: fixtureId,
            season: fixture.season,
            report: draft,
            signedAt: signed,
            uid: user.uid,
            name: draft.signedBy ?? 'Commissioner',
            place:
                officials.commissionerDuty?.place ?? OfficialPlace.commissioner,
          );
      if (ref.mounted) {
        _look(ref.read(sentCommissionerReportProvider(fixtureId)).value);
      }
    } catch (_) {
      if (ref.mounted) state = true;
    } finally {
      _sending = false;
    }
  }

  /// Refused: open it again, correct it and sign again.
  void unlock() {
    final draft = _draft;
    if (draft == null) return;
    state = false;
    ref
        .read(commissionerDraftProvider(fixtureId).notifier)
        .save(draft.withoutSignature());
  }
}

final commissionerSenderProvider =
    NotifierProvider.family<CommissionerSender, bool, String>(
      CommissionerSender.new,
    );

/// When the app opens: a signed report still on this phone goes out.
final commissionerResumeProvider = Provider<void>(
  (ref) => resumeSigned(
    ref,
    (uid) => CommissionerDraftNotifier.keyFor(uid, ''),
    (id) => ref.listen(
      commissionerSenderProvider(id),
      (_, _) {},
      fireImmediately: true,
    ),
  ),
);
