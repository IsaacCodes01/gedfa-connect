import 'dart:async';
import 'dart:typed_data';

import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';

/// GEDFA's side of the signed reports, for tests: what was asked of it, and
/// a signal that can go or a "no".
class FakeReports implements MatchReportRepository {
  FakeReports([this.server, this.notes]);

  SentReport? server;
  Map<String, dynamic>? notes;
  bool refuse = false;

  /// With no signal Firestore shows the report at once, without a time.
  bool noSignal = false;

  /// Photos: what came, or what goes wrong.
  final photos = <int>[];
  Object? photoError;

  /// Every listening screen; empty = nobody asked (the club's phone).
  int listened = 0;
  final asked = <String>[];
  MatchReport? corrected;
  final _changes = StreamController<SentReport?>.broadcast();

  void arrive(SentReport? report) => _changes.add(server = report);

  /// The signal is back: GEDFA's own time is on it.
  void signalBack() => arrive(_with(server!, sentAt: DateTime(2026, 12, 20)));

  static SentReport _with(
    SentReport s, {
    DateTime? sentAt,
    ReportStatus? status,
    String? returnReason,
  }) => SentReport(
    report: s.report,
    status: status ?? s.status,
    refereeName: s.refereeName,
    signedAt: s.signedAt,
    sentAt: sentAt ?? s.sentAt,
    returnReason: returnReason,
    returnedAt: returnReason == null ? null : DateTime(2026, 12, 20),
  );

  @override
  Stream<SentReport?> watch(String fixtureId) async* {
    listened++;
    yield server;
    yield* _changes.stream;
  }

  @override
  Stream<List<SentReport>> watchReturned(String uid) =>
      Stream.value([if (server?.isReturned ?? false) server!]);

  @override
  Stream<List<MatchReport>> watchStats(String season) =>
      Stream.value([if (server?.isApproved ?? false) server!.report]);

  @override
  Future<int> repairStats() async => 0;

  @override
  Stream<List<WaitingReport>> watchToReview(String season) =>
      Stream.value(const []);

  @override
  Stream<Map<String, dynamic>?> watchNotes(String fixtureId) =>
      Stream.value(notes);

  @override
  Future<String> uploadSheetPhoto(String fixtureId, Uint8List photo) async {
    if (photoError case final error?) throw error;
    photos.add(photo.length);
    return 'https://example.com/sheet.jpg';
  }

  @override
  Future<Map<String, dynamic>?> award(String fixtureId) async => null;

  @override
  Future<void> send({
    required String fixtureId,
    required String season,
    required MatchReport report,
    required DateTime signedAt,
    required String uid,
    required String name,
    Map<String, dynamic>? award,
  }) async {
    asked.add('send by $name');
    if (refuse) throw StateError('permission-denied');
    notes = reportNotes(report);
    arrive(
      SentReport(
        report: report,
        status: ReportStatus.submitted,
        refereeName: name,
        signedAt: signedAt,
        sentAt: noSignal ? null : signedAt,
      ),
    );
    if (noSignal) await Completer<void>().future;
  }

  @override
  Future<void> correct(
    Fixture f,
    MatchReport after, {
    required String by,
  }) async {
    asked.add('correct');
    corrected = after;
  }

  @override
  Future<void> approve(
    String fixtureId, {
    required String by,
    required String byName,
  }) async => asked.add('approve');

  @override
  Future<void> sendBack(
    String fixtureId, {
    required String reason,
    required String by,
  }) async => asked.add('back: $reason');

  @override
  Future<void> setAward(
    String fixtureId, {
    required MatchScore? score,
    String reason = '',
    required String by,
  }) async => asked.add(
    score == null ? 'no award' : 'award ${scoreText(score)} ($reason)',
  );
}
