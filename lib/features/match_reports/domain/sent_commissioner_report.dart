import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// Where a sent commissioner's report is. The FA marks it as read, or sends
/// it back to be corrected (4d5).
enum CommissionerStatus { submitted, returned, read }

/// One report in a list, and its match.
typedef UnreadReport = ({String fixtureId, SentCommissionerReport sent});

/// `commissionerReports/{fixtureId}` (4d4): what the commissioner signed and
/// sent. Only the FA and the writer can read it.
class SentCommissionerReport {
  const SentCommissionerReport({
    required this.report,
    required this.status,
    required this.writerName,
    required this.signedAt,
    this.writerId = '',
    this.place = OfficialPlace.commissioner,
    this.sentAt,
    this.returnReason,
    this.returnedAt,
    this.readAt,
    this.readByName,
  });

  final CommissionerReport report;
  final CommissionerStatus status;
  final String writerName;

  /// Never marked as read by themselves (4d5).
  final String writerId;

  /// The referee, when the match had no commissioner (4d8).
  final OfficialPlace place;

  /// The phone's clock: signed in time is in time, also when the signal
  /// comes later (as for the referee's report).
  final DateTime signedAt;

  /// When GEDFA got it; null while this phone is still sending.
  final DateTime? sentAt;
  final String? returnReason;
  final DateTime? returnedAt;
  final DateTime? readAt;
  final String? readByName;

  /// With the FA, not read yet.
  bool get isWaiting => status == CommissionerStatus.submitted;
  bool get isReturned => status == CommissionerStatus.returned;
  bool get isRead => status == CommissionerStatus.read;

  /// Signed more than 24 hours after the final whistle.
  bool isLate(Fixture f, {DateTime? finalWhistle}) =>
      signedAt.isAfter(SentReport.dueAt(f, finalWhistle: finalWhistle));

  CommissionerForm form(Fixture f) => CommissionerForm.signed(f, report);
}
