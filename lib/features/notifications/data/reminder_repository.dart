import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/notifications/data/notification_writer.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';

const _timeout = Duration(seconds: 15);

/// A club: when GEDFA last reminded it today of [fixtureId]'s sheet, from
/// its own bell.
DateTime? remindedOf(
  List<AppNotification> notes,
  String fixtureId,
  DateTime now,
) => notes
    .where(
      (n) =>
          n.kind == NotificationKind.sheetReminder && n.targetId == fixtureId,
    )
    .map((n) => n.updatedAt)
    .nonNulls
    .where((at) => DateUtils.isSameDay(at.toLocal(), now.toLocal()))
    .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);

/// The FA's Remind button (HT6): a note in the club's bell (no team sheet
/// yet), or the referee's or commissioner's (the report is late). There is one note for each
/// match, club and day, so its time is the last reminder: every FA official
/// sees it, and the rules let the next one through after 10 minutes.
class ReminderRepository {
  ReminderRepository(this._db);

  final FirebaseFirestore _db;

  static String sheetKey(String fixtureId, String teamId) =>
      '$fixtureId team:$teamId';
  static String reportKey(String fixtureId, String uid) =>
      '$fixtureId person:$uid';

  static String _match(Fixture f) =>
      '${f.home.shortName} v ${f.away.shortName}';

  Future<void> remindSheet(Fixture f, FixtureSide side) {
    final batch = _db.batch();
    NotificationWriter(_db).forTeamInBatch(
      batch,
      kind: NotificationKind.sheetReminder,
      teamId: side.id,
      teamName: side.name,
      groupKey: f.id,
      targetId: f.id,
      name:
          '${_match(f)}${AppNotification.lineBreak}'
          'It locks at ${formatTime(f.sheetDueAt!)}. After that nobody can '
          'make or change it.',
    );
    return batch.commit().timeout(_timeout);
  }

  static NotificationKind reportKind(ReportDuty duty) => duty.isCommissioner
      ? NotificationKind.commissionerReminder
      : NotificationKind.reportReminder;

  Future<void> remindReport(ReportDuty duty) {
    final batch = _db.batch();
    NotificationWriter(_db).forPersonInBatch(
      batch,
      kind: reportKind(duty),
      uid: duty.person.uid,
      groupKey: duty.fixture.id,
      targetId: duty.fixture.id,
      line:
          '${_match(duty.fixture)}${AppNotification.lineBreak}'
          'It was due ${duty.dueText}. Send it as soon as you can.',
    );
    return batch.commit().timeout(_timeout);
  }

  /// Today's reminders of one [kind]: [sheetKey] / [reportKey] → when.
  Stream<Map<String, DateTime>> watchToday(NotificationKind kind) => _db
      .collection(FirestorePaths.notifications)
      .where('kind', isEqualTo: kind.name)
      .where('day', isEqualTo: NotificationWriter.dayKey())
      .snapshots()
      .map(
        (snap) => {
          for (final d in snap.docs)
            '${d.data()['targetId']} ${d.data()['audience']}':
                // Null for a moment while this phone is still sending it
                (d.data()['updatedAt'] as Timestamp?)?.toDate() ??
                DateTime.now(),
        },
      );
}

final reminderRepositoryProvider = Provider<ReminderRepository>(
  (ref) => ReminderRepository(sessionFirestore(ref)),
);

/// The FA: today's reminders, of a team sheet or a match report.
final remindersProvider = StreamProvider.autoDispose
    .family<Map<String, DateTime>, NotificationKind>(
      (ref, kind) => ref.watch(reminderRepositoryProvider).watchToday(kind),
    );
