import 'dart:async';

import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// GEDFA's side of the commissioner's reports, for tests: what came, with
/// a signal that can go or a "no" (like `FakeReports`).
class FakeCommissionerReports implements CommissionerReportRepository {
  FakeCommissionerReports([this.server]);

  SentCommissionerReport? server;
  bool refuse = false;

  /// The lists of reports don't open.
  bool listFails = false;

  /// With no signal Firestore shows the report at once, without a time.
  bool noSignal = false;
  final sent = <CommissionerReport>[];
  final _changes = StreamController<SentCommissionerReport?>.broadcast();

  void arrive(SentCommissionerReport? report) => _changes.add(server = report);

  void signalBack() => arrive(
    SentCommissionerReport(
      report: server!.report,
      status: server!.status,
      writerName: server!.writerName,
      signedAt: server!.signedAt,
      sentAt: DateTime(2027, 1, 9, 20, 5),
    ),
  );

  // ---------- The FA (4d5) ----------
  final asked = <String>[];

  void _to(CommissionerStatus status, {String? by, String? reason}) => arrive(
    SentCommissionerReport(
      report: server!.report,
      status: status,
      writerName: server!.writerName,
      writerId: server!.writerId,
      signedAt: server!.signedAt,
      sentAt: server!.sentAt,
      readByName: by,
      readAt: by == null ? null : DateTime(2027, 1, 10, 8, 10),
      returnReason: reason,
    ),
  );

  @override
  Future<void> markRead(
    String fixtureId, {
    required String by,
    required String byName,
  }) async {
    if (refuse) throw StateError('permission-denied');
    asked.add('read');
    _to(CommissionerStatus.read, by: byName);
  }

  @override
  Future<void> sendBack(
    String fixtureId, {
    required String reason,
    required String by,
  }) async {
    asked.add('back: $reason');
    _to(CommissionerStatus.returned, reason: reason);
  }

  @override
  Stream<List<UnreadReport>> watchSeason(String season) => listFails
      ? Stream.error(StateError('permission-denied'))
      : Stream.value([if (server != null) (fixtureId: 'm1', sent: server!)]);

  @override
  Stream<List<UnreadReport>> watchMine(String season, String uid) => listFails
      ? Stream.error(StateError('permission-denied'))
      : Stream.value([
          if (server?.writerId == uid) (fixtureId: 'm1', sent: server!),
        ]);

  @override
  Stream<SentCommissionerReport?> watch(String fixtureId) async* {
    yield server;
    yield* _changes.stream;
  }

  @override
  Future<void> send({
    required String fixtureId,
    required String season,
    required CommissionerReport report,
    required DateTime signedAt,
    required String uid,
    required String name,
    required OfficialPlace place,
  }) async {
    if (refuse) throw StateError('permission-denied');
    sent.add(report);
    arrive(
      SentCommissionerReport(
        report: report,
        status: CommissionerStatus.submitted,
        writerName: name,
        writerId: uid,
        place: place,
        signedAt: signedAt,
        sentAt: noSignal ? null : signedAt,
      ),
    );
    if (noSignal) await Completer<void>().future;
  }
}
