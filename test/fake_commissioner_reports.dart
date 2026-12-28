import 'dart:async';

import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';

/// GEDFA's side of the commissioner's reports, for tests: what came, with
/// a signal that can go or a "no" (like `FakeReports`).
class FakeCommissionerReports implements CommissionerReportRepository {
  FakeCommissionerReports([this.server]);

  SentCommissionerReport? server;
  bool refuse = false;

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
  }) async {
    if (refuse) throw StateError('permission-denied');
    sent.add(report);
    arrive(
      SentCommissionerReport(
        report: report,
        status: CommissionerStatus.submitted,
        writerName: name,
        signedAt: signedAt,
        sentAt: noSignal ? null : signedAt,
      ),
    );
    if (noSignal) await Completer<void>().future;
  }
}
