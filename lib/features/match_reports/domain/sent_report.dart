import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';

enum ReportStatus { submitted, returned, approved }

/// A match whose report waits for the FA, and when it was sent.
typedef WaitingReport = ({String fixtureId, DateTime? sentAt});

/// `matchReports/{fixtureId}` (4b): the report the referee signed and sent.
/// The FA and the referee read it; the two clubs once it is approved.
class SentReport {
  const SentReport({
    required this.report,
    required this.status,
    required this.refereeName,
    required this.signedAt,
    this.sentAt,
    this.approvedAt,
    this.returnReason,
    this.returnedAt,
  });

  final MatchReport report;
  final ReportStatus status;
  final String refereeName;

  /// When the referee signed: the phone's clock. With no signal it may
  /// arrive much later; signed in time is in time (Isaac).
  final DateTime signedAt;

  /// When GEDFA got it; null while this phone is still sending.
  final DateTime? sentAt;
  final DateTime? approvedAt;
  final String? returnReason;
  final DateTime? returnedAt;

  bool get isApproved => status == ReportStatus.approved;
  bool get isReturned => status == ReportStatus.returned;

  /// 24 hours after the final whistle.
  static const deadline = Duration(hours: 24);

  static DateTime dueAt(Fixture f, {DateTime? finalWhistle}) =>
      (finalWhistle ?? f.kickoffAt!.add(Fixture.matchLength)).add(deadline);

  bool isLate(Fixture f) => signedAt.isAfter(
    dueAt(f, finalWhistle: report.end.times[ReportTime.finalWhistle]),
  );
}

MatchScore playedScore(MatchReport r) {
  final (home, away) = r.score();
  return (home: home, away: away);
}

MatchScore? penaltyScore(MatchReport r) => r.end.kicks.isEmpty
    ? null
    : (home: r.shootout.score(home: true), away: r.shootout.score(home: false));

/// What the match says about [r]: `fixtures.result`, without the award.
Map<String, dynamic> resultMap(MatchReport r, {MatchScore? sent}) => {
  ...scoreMap(playedScore(r)),
  'status': 'submitted',
  'ending': r.end.ending.name,
  'minute': ?r.end.minute,
  if (penaltyScore(r) case final p?) 'penalties': scoreMap(p),
  if (sent != null) 'sent': scoreMap(sent),
};

/// The report's own fields that the FA may correct. **No** incidents,
/// notes, sheet photo or "serious injury": clubs read this document after the approval.
Map<String, dynamic> reportBody(MatchReport r) {
  final end = r.end.toMap()
    ..remove('incidents')
    ..remove('ownIncident')
    ..remove('notes')
    ..remove('sheetPhotoUrl');
  return {
    'events': [for (final e in r.timeline) e.toMap()..remove('serious')],
    'addedTime': {for (final e in r.addedTime.entries) '${e.key}': e.value},
    'end': end,
    'score': scoreMap(playedScore(r)),
    'ending': r.end.ending.name,
    'minute': ?r.end.minute,
    if (penaltyScore(r) case final p?) 'penalties': scoreMap(p),
  };
}

/// `matchReportNotes/{fixtureId}`: for the FA only.
Map<String, dynamic> reportNotes(MatchReport r) => {
  'incidents': r.end.incidents,
  if ((r.end.ownIncident ?? '').trim().isNotEmpty)
    'ownIncident': r.end.ownIncident!.trim(),
  if (r.end.notes.trim().isNotEmpty) 'notes': r.end.notes.trim(),
  'sheetPhotoUrl': ?r.end.sheetPhotoUrl,
  'serious': [
    for (final e in r.events)
      if (e.serious) e.id,
  ],
};

/// The private half put back, for the FA and the referee.
MatchReport withNotes(MatchReport r, Map<String, dynamic>? notes) {
  if (notes == null) return r;
  final serious = {...(notes['serious'] as List? ?? const []).whereType<int>()};
  return r.copyWith(
    events: [
      for (final e in r.events) serious.contains(e.id) ? e.asSerious() : e,
    ],
    end: r.end
        .copyWith(
          incidents: [
            ...(notes['incidents'] as List? ?? const []).whereType<String>(),
          ],
          notes: notes['notes'] as String? ?? '',
        )
        .withOwnIncident(notes['ownIncident'] as String?)
        .withSheetPhoto(notes['sheetPhotoUrl'] as String?),
  );
}
