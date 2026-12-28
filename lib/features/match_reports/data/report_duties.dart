import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_draft.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';

/// The time, a minute at a time: "3 h left" moves on by itself.
final minuteProvider = Provider<DateTime>((ref) {
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return DateTime.now();
});

UserRole? _role(Ref ref) =>
    ref.watch(appUserProvider.select((a) => a.value?.role));

/// A referee: the reports I still have to send.
final myReportDutiesProvider = Provider<List<ReportDuty>>((ref) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  if (uid == null || _role(ref) != UserRole.referee) return const [];
  final duties = ReportDuty.of(
    ref.watch(seasonFixturesProvider).value ?? const [],
    ref.watch(myAppointmentsProvider).value ?? const {},
    ref.watch(minuteProvider),
    only: uid,
  );
  return [
    for (final d in duties)
      // Signed and waiting for signal: nothing left to do
      if (ref.watch(reportDraftProvider(d.fixture.id)).report?.signedAt == null)
        d,
  ];
});

/// A referee: my reports the FA sent back.
final myReturnedReportsProvider = StreamProvider<List<SentReport>>((ref) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  if (uid == null || _role(ref) != UserRole.referee) {
    return Stream.value(const []);
  }
  return ref.watch(matchReportRepositoryProvider).watchReturned(uid);
});

/// The FA: reports that are late.
final lateReportsProvider = Provider<List<ReportDuty>>((ref) {
  if (_role(ref) != UserRole.faAdmin) return const [];
  final now = ref.watch(minuteProvider);
  return [
    for (final d in ReportDuty.of(
      ref.watch(seasonFixturesProvider).value ?? const [],
      ref.watch(seasonOfficialsProvider).value ?? const {},
      now,
    ))
      if (d.isLate(now)) d,
  ];
});

/// The FA: the matches whose report waits for a review.
final reportsToReviewProvider = StreamProvider<List<WaitingReport>>((ref) {
  if (_role(ref) != UserRole.faAdmin) return Stream.value(const []);
  return ref.watch(matchReportRepositoryProvider).watchToReview(Season.current);
});

/// The FA: commissioner's reports nobody has read yet (4d5). Not one's own:
/// another FA official reads that one.
final reportsToReadProvider = StreamProvider<List<UnreadReport>>((ref) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  if (uid == null || _role(ref) != UserRole.faAdmin) {
    return Stream.value(const []);
  }
  return ref
      .watch(commissionerReportRepositoryProvider)
      .watchToRead(Season.current)
      .map(
        (all) => [
          for (final r in all)
            if (r.sent.writerId != uid) r,
        ],
      );
});

/// A commissioner, referee or FA official: my reports the FA sent back.
final myReturnedCommissionerReportsProvider =
    StreamProvider<List<UnreadReport>>((ref) {
      final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
      if (uid == null ||
          !const [UserRole.referee, UserRole.faAdmin].contains(_role(ref))) {
        return Stream.value(const []);
      }
      return ref.watch(commissionerReportRepositoryProvider).watchReturned(uid);
    });

/// The bell's notes about reports: worked out, never saved. Their IDs stay
/// the same, so "read" works as for every other note.
final reportBellProvider = Provider<List<AppNotification>>((ref) {
  final now = ref.watch(minuteProvider);
  return [
    for (final d in ref.watch(myReportDutiesProvider)) ...d.reminders(now),
    for (final r in ref.watch(myReturnedReportsProvider).value ?? const [])
      AppNotification(
        id: 'reportReturned_${r.report.fixtureId}',
        audience: 'person',
        kind: NotificationKind.reportReturned,
        teamId: '',
        teamName: '',
        names: ['"${r.returnReason}" Correct it, then sign it again.'],
        count: 1,
        updatedAt: r.returnedAt,
        targetId: r.report.fixtureId,
      ),
    for (final r
        in ref.watch(myReturnedCommissionerReportsProvider).value ??
            const <UnreadReport>[])
      AppNotification(
        id: 'commissionerReturned_${r.fixtureId}',
        audience: 'person',
        kind: NotificationKind.reportReturned,
        teamId: '',
        teamName: '',
        names: [
          "Your commissioner's report: \"${r.sent.returnReason}\" Correct "
              'it, then sign it again.',
        ],
        count: 1,
        updatedAt: r.sent.returnedAt,
        targetId: r.fixtureId,
      ),
    for (final d in ref.watch(lateReportsProvider)) ?d.lateNote(now),
  ];
});
