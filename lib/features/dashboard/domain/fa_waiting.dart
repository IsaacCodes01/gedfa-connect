import 'package:gedfa_connect/features/group_photos/domain/group_photo.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';

/// What is waiting for the FA right now (the dashboard's "Needs you",
/// 2.12a). Each number opens its own screen.
class FaWaiting {
  const FaWaiting({
    required this.newTeams,
    required this.teamChanges,
    required this.players,
    required this.screening,
    required this.payments,
    required this.correctionsBack,
    this.oldestPlayer,
    this.paymentTeams = 0,
    this.paymentAmount = 0,
    this.lateReports = const [],
    this.lateCommissioners = const [],
    this.latePhotos = const [],
    this.reportsToReview = const [],
    this.reportsToRead = const [],
  });

  /// Team registration requests to review.
  final int newTeams;

  /// Teams with a name, short name, logo or competition change waiting.
  final int teamChanges;

  /// Division players to approve (new and changed).
  final int players;

  /// Since when the first of them waits (HT6).
  final DateTime? oldestPlayer;

  /// Juvenile players waiting for a screening day.
  final int screening;

  /// Season fee payments sent by teams, not confirmed yet.
  final int payments;

  /// The teams that sent them, and how much together (HT6).
  final int paymentTeams;
  final int paymentAmount;

  /// Teams that sent back a correction the FA asked for (2.11b).
  final int correctionsBack;

  /// Match reports that are late, and those to review (4b2, 4c).
  final List<ReportDuty> lateReports;

  /// Commissioner's reports that are late (4d6).
  final List<ReportDuty> lateCommissioners;

  /// Group photos nobody has sent in time (4d7).
  final List<PhotoDuty> latePhotos;
  final List<WaitingReport> reportsToReview;

  /// Commissioner's reports to read (4d5).
  final List<UnreadReport> reportsToRead;

  int get total =>
      newTeams +
      teamChanges +
      players +
      screening +
      payments +
      correctionsBack +
      lateReports.length +
      lateCommissioners.length +
      latePhotos.length +
      reportsToReview.length +
      reportsToRead.length;

  bool get isEmpty => total == 0;

  /// Without the referees' reports of [matches]: the match day list shows
  /// them. The commissioners' stay: it doesn't.
  FaWaiting without(Set<String> matches) => FaWaiting(
    newTeams: newTeams,
    teamChanges: teamChanges,
    players: players,
    screening: screening,
    payments: payments,
    correctionsBack: correctionsBack,
    oldestPlayer: oldestPlayer,
    paymentTeams: paymentTeams,
    paymentAmount: paymentAmount,
    lateReports: [
      for (final d in lateReports)
        if (!matches.contains(d.fixture.id)) d,
    ],
    reportsToReview: [
      for (final r in reportsToReview)
        if (!matches.contains(r.fixtureId)) r,
    ],
    reportsToRead: reportsToRead,
    lateCommissioners: lateCommissioners,
    latePhotos: latePhotos,
  );
}
