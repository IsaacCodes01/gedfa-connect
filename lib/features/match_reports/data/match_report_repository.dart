import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/data/sheet_photo_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_stats.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart'
    show firebaseStorageProvider;

const _timeout = Duration(seconds: 15);

/// The signed reports (4b, 4c). Three documents move together, like a meal
/// going out: the **score** on the match (everyone sees it), the
/// **report** (the clubs after the FA's approval) and the **notes** for
/// the FA only.
class MatchReportRepository {
  MatchReportRepository(this._db, this._storage);

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> _report(String id) =>
      _db.doc(FirestorePaths.matchReport(id));
  DocumentReference<Map<String, dynamic>> _notes(String id) =>
      _db.doc(FirestorePaths.matchReportNotes(id));
  DocumentReference<Map<String, dynamic>> _match(String id) =>
      _db.doc(FirestorePaths.fixture(id));

  DocumentReference<Map<String, dynamic>> _stats(String id) =>
      _db.doc(FirestorePaths.matchStat(id));

  Stream<SentReport?> watch(String fixtureId) =>
      _report(fixtureId).snapshots().map((s) => _read(s.data()));

  Stream<Map<String, dynamic>?> watchNotes(String fixtureId) =>
      _notes(fixtureId).snapshots().map((s) => s.data());

  /// A referee's reports the FA sent back (4b2).
  Stream<List<SentReport>> watchReturned(String uid) => _db
      .collection(FirestorePaths.matchReports)
      .where('refereeId', isEqualTo: uid)
      .where('status', isEqualTo: ReportStatus.returned.name)
      .snapshots()
      .map((s) => [for (final d in s.docs) ?_read(d.data())]);

  /// The FA: matches whose report waits for a review, the oldest first.
  Stream<List<WaitingReport>> watchToReview(String season) => _db
      .collection(FirestorePaths.matchReports)
      .where('season', isEqualTo: season)
      .where('status', isEqualTo: ReportStatus.submitted.name)
      .snapshots()
      .map((s) {
        final now = DateTime.now();
        return [
          for (final d in s.docs)
            (
              fixtureId: d.id,
              sentAt: (d.data()['sentAt'] as Timestamp?)?.toDate(),
            ),
        ]..sort((a, b) => (a.sentAt ?? now).compareTo(b.sentAt ?? now));
      });

  /// Everyone with a role: the approved matches of the season, without
  /// their private parts (Season stats).
  Stream<List<MatchReport>> watchStats(String season) => _db
      .collection(FirestorePaths.matchStats)
      .where('season', isEqualTo: season)
      .snapshots()
      .map((s) => [for (final d in s.docs) ?matchStatsFrom(d.data())]);

  static SentReport? _read(Map<String, dynamic>? m) {
    if (m == null) return null;
    final teams = m['teamIds'] as List;
    final report = MatchReport.fromMap({
      ...m,
      'homeId': teams[0],
      'awayId': teams[1],
    });
    if (report == null) return null;
    DateTime? time(String key) => (m[key] as Timestamp?)?.toDate();
    return SentReport(
      report: report,
      status:
          ReportStatus.values.where((s) => s.name == m['status']).firstOrNull ??
          ReportStatus.submitted,
      refereeName: m['refereeName'] as String? ?? '',
      signedAt: time('signedAt') ?? DateTime(2000),
      sentAt: time('sentAt'),
      approvedAt: time('approvedAt'),
      returnReason: m['returnReason'] as String?,
      returnedAt: time('returnedAt'),
    );
  }

  /// The referee's Send. No time limit: with no signal Firestore keeps it.
  Future<void> send({
    required String fixtureId,
    required String season,
    required MatchReport report,
    required DateTime signedAt,
    required String uid,
    required String name,
    Map<String, dynamic>? award,
  }) {
    final batch = _db.batch()
      ..set(_report(fixtureId), {
        'fixtureId': fixtureId,
        'season': season,
        'teamIds': [report.homeId, report.awayId],
        'refereeId': uid,
        'refereeName': name,
        'status': ReportStatus.submitted.name,
        ...reportBody(report),
        'squads': {
          for (final e in report.squads.entries) e.key: e.value.toMap(),
        },
        'signedAt': Timestamp.fromDate(signedAt),
        'sentAt': FieldValue.serverTimestamp(),
      })
      ..set(_notes(fixtureId), {
        'fixtureId': fixtureId,
        'refereeId': uid,
        ...reportNotes(report),
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..update(_match(fixtureId), {
        // An award already made stays (a report sent back and sent again)
        'result': {...resultMap(report), 'awarded': ?award},
      });
    return batch.commit();
  }

  /// Uploads the signed sheet (4b3); a new name each time. Gives its link.
  Future<String> uploadSheetPhoto(String fixtureId, Uint8List photo) async {
    final file = _storage.ref(
      StoragePaths.sheetPhoto(fixtureId, DateTime.now().millisecondsSinceEpoch),
    );
    await file
        .putData(photo, SettableMetadata(contentType: 'image/jpeg'))
        .timeout(const Duration(seconds: 90));
    return file.getDownloadURL();
  }

  /// The raw award on the match, to keep it word for word.
  Future<Map<String, dynamic>?> award(String fixtureId) async {
    final snap = await _match(fixtureId).get();
    final result = snap.data()?['result'];
    return result is Map
        ? (result['awarded'] as Map?)?.cast<String, dynamic>()
        : null;
  }

  // ---------- The FA (4c) ----------

  /// Saves the FA's correction. The match is only touched when the score
  /// or the ending changed; then the referee's score is kept beside it.
  Future<void> correct(Fixture f, MatchReport after, {required String by}) {
    final before = f.result!;
    final played = playedScore(after);
    final batch = _db.batch();
    final body = reportBody(after);
    batch.update(_report(f.id), {
      ...body,
      for (final key in const ['minute', 'penalties'])
        if (!body.containsKey(key)) key: FieldValue.delete(),
      'correctedBy': by,
      'correctedAt': FieldValue.serverTimestamp(),
    });
    final same =
        played == before.score &&
        penaltyScore(after) == before.penalties &&
        after.end.ending.name == before.ending &&
        after.end.minute == before.minute;
    if (!same) {
      final result = resultMap(after);
      batch.update(_match(f.id), {
        for (final e in result.entries) 'result.${e.key}': e.value,
        for (final key in const ['minute', 'penalties'])
          if (!result.containsKey(key)) 'result.$key': FieldValue.delete(),
        if (played != before.score)
          'result.sent': scoreMap(before.sent ?? before.score),
      });
    }
    return batch.commit().timeout(_timeout);
  }

  /// Approves, and writes the short copy for Season stats in the same
  /// batch: both or neither. The report is read again, so the copy has
  /// what another FA official may have corrected a moment ago.
  Future<void> approve(
    String fixtureId, {
    required String by,
    required String byName,
  }) async {
    final report = await _report(fixtureId).get().timeout(_timeout);
    final batch = _db.batch()
      ..update(_report(fixtureId), {
        'status': ReportStatus.approved.name,
        'approvedBy': by,
        'approvedByName': byName,
        'approvedAt': FieldValue.serverTimestamp(),
      })
      ..update(_match(fixtureId), {'result.status': ReportStatus.approved.name})
      ..set(_stats(fixtureId), _statsOf(report.data())!);
    await batch.commit().timeout(_timeout);
  }

  static Map<String, dynamic>? _statsOf(Map<String, dynamic>? report) {
    final read = _read(report);
    return read == null
        ? null
        : {
            ...matchStatsMap(read.report),
            'season': report!['season'],
            'updatedAt': FieldValue.serverTimestamp(),
          };
  }

  /// FA: the short copy of every report approved before it existed (27 Dec
  /// 2026). Safe to run again. Returns how many it made.
  Future<int> repairStats() async {
    final approved = await _db
        .collection(FirestorePaths.matchReports)
        .where('status', isEqualTo: ReportStatus.approved.name)
        .get()
        .timeout(_timeout);
    final copies = await _db
        .collection(FirestorePaths.matchStats)
        .get()
        .timeout(_timeout);
    final there = {for (final c in copies.docs) c.id};
    var made = 0;
    for (final r in approved.docs) {
      if (there.contains(r.id)) continue;
      final stats = _statsOf(r.data());
      if (stats == null) continue;
      await _stats(r.id).set(stats).timeout(_timeout);
      made++;
    }
    return made;
  }

  Future<void> sendBack(
    String fixtureId, {
    required String reason,
    required String by,
  }) => _report(fixtureId)
      .update({
        'status': ReportStatus.returned.name,
        'returnReason': reason.trim(),
        'returnedBy': by,
        'returnedAt': FieldValue.serverTimestamp(),
      })
      .timeout(_timeout);

  /// The FA gives the result ([score] null takes it back).
  Future<void> setAward(
    String fixtureId, {
    required MatchScore? score,
    String reason = '',
    required String by,
  }) => _match(fixtureId)
      .update({
        'result.awarded': score == null
            ? FieldValue.delete()
            : {
                ...scoreMap(score),
                'reason': reason.trim(),
                'by': by,
                'at': FieldValue.serverTimestamp(),
              },
      })
      .timeout(_timeout);
}

final matchReportRepositoryProvider = Provider<MatchReportRepository>(
  (ref) => MatchReportRepository(
    sessionFirestore(ref),
    ref.watch(firebaseStorageProvider),
  ),
);

/// One match's sent report. A club may only listen once the match says it
/// is approved: before that the rules refuse it.
final sentReportProvider = StreamProvider.family<SentReport?, String>(
  (ref, fixtureId) => ref.watch(matchReportRepositoryProvider).watch(fixtureId),
);

/// The one source of Season stats, for the FA, the teams and the referees:
/// everyone sees the same numbers.
final matchStatsProvider = StreamProvider<List<MatchReport>>(
  (ref) => ref.watch(matchReportRepositoryProvider).watchStats(Season.current),
);

final reportNotesProvider =
    StreamProvider.family<Map<String, dynamic>?, String>(
      (ref, fixtureId) =>
          ref.watch(matchReportRepositoryProvider).watchNotes(fixtureId),
    );

/// Sends a signed draft (4b). The phone's copy goes only when GEDFA has
/// confirmed the report ([SentReport.sentAt] is GEDFA's own time): with no
/// signal Firestore already shows it as if it were there.
/// True = GEDFA refused it.
class ReportSender extends Notifier<bool> {
  ReportSender(this.fixtureId);

  final String fixtureId;
  bool _sending = false;
  Timer? _later;

  @override
  bool build() {
    ref.watch(appUserProvider.select((a) => a.value?.uid));
    _sending = false;
    ref.onDispose(() => _later?.cancel());
    // Unlike the report, a photo isn't kept in a queue by Firebase: it is
    // tried again when the signal is back
    ref.listen(isOnlineProvider, (_, next) {
      // Not one GEDFA refused: that waits for the referee
      if ((next.value ?? false) && !state) send();
    });
    ref.listen(sentReportProvider(fixtureId), (_, next) => _look(next.value));
    scheduleMicrotask(send);
    return false;
  }

  MatchReport? get _draft => ref.read(reportDraftProvider(fixtureId)).report;

  bool _isMine(SentReport? there) {
    final signed = _draft?.signedAt;
    return there != null &&
        signed != null &&
        sameMoment(there.signedAt, signed);
  }

  void _look(SentReport? there) {
    if (_isMine(there) && there!.sentAt != null) {
      ref.read(reportDraftProvider(fixtureId).notifier).clear();
      ref.read(sheetPhotoDraftProvider(fixtureId).notifier).clear();
    }
  }

  /// The photo goes first (4b3). Null: no signal yet, tried again later.
  Future<MatchReport?> _withPhoto(MatchReport draft) async {
    final photo = ref.read(sheetPhotoDraftProvider(fixtureId));
    if (photo == null || draft.end.sheetPhotoUrl != null) return draft;
    try {
      final url = await ref
          .read(matchReportRepositoryProvider)
          .uploadSheetPhoto(fixtureId, photo);
      if (!ref.mounted) return null;
      final ready = draft.copyWith(end: draft.end.withSheetPhoto(url));
      // Kept, so it is never uploaded twice
      await ref.read(reportDraftProvider(fixtureId).notifier).save(ready);
      return ready;
    } on FirebaseException catch (e) {
      if (const {'unauthorized', 'unauthenticated'}.contains(e.code)) rethrow;
    } on TimeoutException {
      // A weak signal
    }
    if (ref.mounted) {
      _later?.cancel();
      _later = Timer(const Duration(seconds: 30), send);
    }
    return null;
  }

  Future<void> send() async {
    if (_sending || !ref.mounted) return;
    _later?.cancel();
    var draft = _draft;
    final user = ref.read(appUserProvider).value;
    final signed = draft?.signedAt;
    if (draft == null || signed == null || user == null) return;
    _sending = true;
    state = false;
    try {
      final repository = ref.read(matchReportRepositoryProvider);
      final there = await ref.read(sentReportProvider(fixtureId).future);
      if (!ref.mounted) return;
      if (_isMine(there)) {
        // There already, or still in Firestore's own queue: [_look] waits
        _look(there);
        return;
      }
      final fixture = await ref.read(fixtureProvider(fixtureId).future);
      if (fixture == null || !ref.mounted) return;
      draft = await _withPhoto(draft);
      if (draft == null || !ref.mounted) return;
      await repository.send(
        fixtureId: fixtureId,
        season: fixture.season,
        report: draft,
        signedAt: signed,
        uid: user.uid,
        name: draft.signedBy ?? 'Referee',
        award: fixture.result?.awarded == null
            ? null
            : await repository.award(fixtureId),
      );
      if (ref.mounted) _look(ref.read(sentReportProvider(fixtureId)).value);
    } catch (_) {
      if (ref.mounted) state = true;
    } finally {
      _sending = false;
    }
  }

  /// Refused: the referee may open it again, correct it and sign again.
  void unlock() {
    final draft = _draft;
    if (draft == null) return;
    state = false;
    ref
        .read(reportDraftProvider(fixtureId).notifier)
        .save(draft.withoutSignature());
  }
}

/// Firestore keeps microseconds, the web only milliseconds.
bool sameMoment(DateTime a, DateTime b) =>
    a.millisecondsSinceEpoch == b.millisecondsSinceEpoch;

final reportSenderProvider =
    NotifierProvider.family<ReportSender, bool, String>(ReportSender.new);

/// When the app opens: a signed report still on this phone goes out.
final reportResumeProvider = Provider<void>(
  (ref) => resumeSigned(
    ref,
    (uid) => ReportDraftNotifier.keyFor(uid, ''),
    (id) =>
        ref.listen(reportSenderProvider(id), (_, _) {}, fireImmediately: true),
  ),
);

/// Finds this person's signed drafts (their keys start with [prefixFor])
/// and starts sending each, by match.
void resumeSigned(
  Ref ref,
  String Function(String uid) prefixFor,
  void Function(String fixtureId) start,
) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  if (uid == null) return;
  final prefs = ref.watch(sharedPreferencesProvider);
  final prefix = prefixFor(uid);
  for (final key in prefs.getKeys().where((k) => k.startsWith(prefix))) {
    try {
      final m = jsonDecode(prefs.getString(key) ?? '{}') as Map;
      if (m['signedAt'] == null) continue;
    } catch (_) {
      continue;
    }
    start(key.substring(prefix.length));
  }
}
