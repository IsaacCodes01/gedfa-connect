import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/group_photos/data/group_photo_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/commissioner_draft.dart';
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

/// The reports I still have to send: a referee's match reports, and the
/// commissioner's reports of a referee or an FA official (4d6).
final myReportDutiesProvider = Provider<List<ReportDuty>>((ref) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  final role = _role(ref);
  if (uid == null || !_writers.contains(role)) return const [];
  final fixtures = ref.watch(seasonFixturesProvider).value ?? const [];
  final mine = ref.watch(myAppointmentsProvider).value ?? const {};
  final now = ref.watch(minuteProvider);
  final settings = ref.watch(leagueSettingsProvider).value;
  // Null = not known: never say that a report is missing then
  final written = ref.watch(myCommissionerReportsProvider).value;
  return [
    if (role == UserRole.referee)
      for (final d in ReportDuty.of(fixtures, mine, now, only: uid))
        // Signed and waiting for signal: nothing left to do
        if (ref.watch(reportDraftProvider(d.fixture.id)).report?.signedAt ==
            null)
          d,
    if (settings != null && written != null)
      for (final d in ReportDuty.commissionersOf(
        fixtures,
        mine,
        now,
        settings: settings,
        sent: {for (final r in written) r.fixtureId},
        only: uid,
      ))
        if (ref
                .watch(commissionerDraftProvider(d.fixture.id))
                .report
                ?.signedAt ==
            null)
          d,
  ]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
});

const _writers = {UserRole.referee, UserRole.faAdmin};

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

/// The FA: every commissioner's report of the season.
final seasonCommissionerReportsProvider = StreamProvider<List<UnreadReport>>((
  ref,
) {
  if (_role(ref) != UserRole.faAdmin) return Stream.value(const []);
  return ref
      .watch(commissionerReportRepositoryProvider)
      .watchSeason(Season.current);
});

/// The FA: commissioner's reports nobody has read yet (4d5). Not one's own:
/// another FA official reads that one.
final reportsToReadProvider = Provider<AsyncValue<List<UnreadReport>>>((ref) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  return ref
      .watch(seasonCommissionerReportsProvider)
      .whenData(
        (all) => [
          for (final r in all)
            if (r.sent.isWaiting && r.sent.writerId != uid) r,
        ],
      );
});

/// The FA: commissioner's reports that are late (4d6).
final lateCommissionerReportsProvider = Provider<List<ReportDuty>>((ref) {
  if (_role(ref) != UserRole.faAdmin) return const [];
  final sent = ref.watch(seasonCommissionerReportsProvider).value;
  final settings = ref.watch(leagueSettingsProvider).value;
  // Not known yet, or not to be read: never say that a report is late
  if (sent == null || settings == null) return const [];
  final now = ref.watch(minuteProvider);
  return [
    for (final d in ReportDuty.commissionersOf(
      ref.watch(seasonFixturesProvider).value ?? const [],
      ref.watch(seasonOfficialsProvider).value ?? const {},
      now,
      settings: settings,
      sent: {for (final r in sent) r.fixtureId},
    ))
      if (d.isLate(now)) d,
  ];
});

/// A commissioner, referee or FA official: my own reports.
final myCommissionerReportsProvider = StreamProvider<List<UnreadReport>>((ref) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  if (uid == null || !_writers.contains(_role(ref))) {
    return Stream.value(const []);
  }
  return ref
      .watch(commissionerReportRepositoryProvider)
      .watchMine(Season.current, uid);
});

/// The ones of them the FA sent back.
final myReturnedCommissionerReportsProvider = Provider<List<UnreadReport>>(
  (ref) => [
    for (final r
        in ref.watch(myCommissionerReportsProvider).value ??
            const <UnreadReport>[])
      if (r.sent.isReturned) r,
  ],
);

/// The bell's notes about reports: worked out, never saved. Their IDs stay
/// the same, so "read" works as for every other note.
final reportBellProvider = Provider<List<AppNotification>>((ref) {
  final now = ref.watch(minuteProvider);
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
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
    for (final r in ref.watch(myReturnedCommissionerReportsProvider))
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
    for (final d in ref.watch(lateCommissionerReportsProvider))
      // One's own has its own reminder above
      if (d.person.uid != uid) ?d.lateNote(now),
    // The group photos (4d7)
    for (final d in ref.watch(myPhotoDutiesProvider)) ...d.reminders(now),
    for (final d in ref.watch(latePhotosProvider))
      if (d.ask.commissionerId != uid) ?d.lateNote(now),
  ];
});
