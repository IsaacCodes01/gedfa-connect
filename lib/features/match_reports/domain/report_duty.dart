import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// Matches before this day were played without match reports in the app
/// (4b came on 25 Dec 2026), so nobody is reminded of them.
final reportsSince = DateTime(2026, 12, 25);

/// A report somebody still has to send (4b2): 24 hours after the final
/// whistle. The match says nothing about the real whistle before the
/// report comes, so it counts from 2 hours after kick-off.
class ReportDuty {
  const ReportDuty(this.fixture, {required this.referee});

  final Fixture fixture;
  final AppointedOfficial referee;

  static const soon = Duration(hours: 3);

  DateTime get endedAt => fixture.kickoffAt!.add(Fixture.matchLength);
  DateTime get dueAt => SentReport.dueAt(fixture);
  bool isLate(DateTime now) => !now.isBefore(dueAt);
  bool isSoon(DateTime now) =>
      !isLate(now) && !now.isBefore(dueAt.subtract(soon));

  /// "RUF v OJO"
  String get match => '${fixture.home.shortName} v ${fixture.away.shortName}';
  String get dueText => '${formatShortDate(dueAt)}, ${formatTime(dueAt)}';

  /// "20 h left", "45 min left", "2 h late", "3 days late"
  String left(DateTime now) {
    final late_ = isLate(now);
    final d = dueAt.difference(now).abs();
    final much = d.inHours >= 48
        ? '${d.inDays} days'
        : d.inHours >= 1
        ? '${d.inHours} h'
        : '${d.inMinutes} min';
    return '$much ${late_ ? 'late' : 'left'}';
  }

  /// Played, a referee appointed, and no report yet; the most urgent first.
  /// [only]: one referee's.
  static List<ReportDuty> of(
    Iterable<Fixture> fixtures,
    Map<String, MatchOfficials> officials,
    DateTime now, {
    String? only,
  }) => [
    for (final f in fixtures)
      if (officials[f.id]?[OfficialPlace.referee] case final referee?
          when f.result == null &&
              f.isPlayed(now) &&
              !f.kickoffAt!.isBefore(reportsSince) &&
              (only == null || referee.uid == only))
        ReportDuty(f, referee: referee),
  ]..sort((a, b) => a.dueAt.compareTo(b.dueAt));

  /// The referee's reminders so far (Isaac): after the match, with 3 hours
  /// left, and when it is late. They are worked out on the phone, so they
  /// are seen when the app is opened; push comes later. Once the report is
  /// sent they go.
  List<AppNotification> reminders(DateTime now) => [
    for (final (kind, at, text) in [
      (NotificationKind.reportToWrite, endedAt, '$match: send it by $dueText.'),
      (
        NotificationKind.reportDueSoon,
        dueAt.subtract(soon),
        '$match: send it by ${formatTime(dueAt)}.',
      ),
      (
        NotificationKind.reportLate,
        dueAt,
        '$match was due $dueText. Send it as soon as you can.',
      ),
    ])
      if (!now.isBefore(at)) _note(kind, at, text, 'person:${referee.uid}'),
  ];

  /// The FA's bell: this report is late.
  AppNotification? lateNote(DateTime now) => isLate(now)
      ? _note(
          NotificationKind.reportLateFa,
          dueAt,
          '$match, ${referee.name}, referee. It was due $dueText.',
          'fa',
        )
      : null;

  AppNotification _note(
    NotificationKind kind,
    DateTime at,
    String text,
    String audience,
  ) => AppNotification(
    id: '${kind.name}_${fixture.id}',
    audience: audience,
    kind: kind,
    teamId: '',
    teamName: '',
    names: [text],
    count: 1,
    updatedAt: at,
    targetId: fixture.id,
  );
}
