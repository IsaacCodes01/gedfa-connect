import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_duty.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// A player whose face doesn't match the registered player (4d7).
class AskedPlayer {
  const AskedPlayer({
    required this.id,
    required this.name,
    this.number,
    this.code,
    this.at,
  });

  final String id;
  final String name;
  final int? number;

  /// The player ID (GEDFA's licence): "GE26-0131".
  final String? code;

  /// When the commissioner recorded it.
  final DateTime? at;

  /// "6 B. Otoo"
  String get label => '${number == null ? '' : '$number '}$name';
}

/// `groupPhotos/{fixtureId}_{teamId}` (4d7): Check players found a face that
/// doesn't match, so the FA wants a photo of the referee, the opposing
/// captain and that player. The commissioner or the player's club sends
/// it; one photo is enough for each player. It is recorded, the match goes
/// on, and the FA decides (Isaac, 28 Dec 2026).
///
/// Think of the note on the kitchen door: "one plate still missing". It
/// says which, and who may bring it; the plates themselves are elsewhere
/// ([GroupPhoto]).
class GroupPhotoAsk {
  const GroupPhotoAsk({
    required this.fixtureId,
    required this.teamId,
    required this.commissionerId,
    required this.commissionerName,
    this.players = const [],
    this.sent = const {},
    this.sentAt,
  });

  final String fixtureId;
  final String teamId;
  final String commissionerId;
  final String commissionerName;

  /// By shirt number.
  final List<AskedPlayer> players;

  /// Players the FA has a photo of.
  final Set<String> sent;
  final DateTime? sentAt;

  String get id => idOf(fixtureId, teamId);
  static String idOf(String fixtureId, String teamId) => '${fixtureId}_$teamId';

  /// Still without a photo.
  List<AskedPlayer> get missing => [
    for (final p in players)
      if (!sent.contains(p.id)) p,
  ];

  /// The commissioner may have corrected a wrong tap: then nobody is left.
  bool get isAsked => players.isNotEmpty;
  bool get isDone => isAsked && missing.isEmpty;

  /// The first of them, for the bell.
  DateTime? get askedAt => missing
      .map((p) => p.at)
      .nonNulls
      .fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);

  /// Who [ids] are: "6 B. Otoo, 9 K. Mensah".
  String namesOf(Iterable<String> ids) => [
    for (final p in players)
      if (ids.contains(p.id)) p.label,
  ].join(', ');
}

/// A photo that is owed: one day after the final whistle, counted like the
/// reports ([ReportDuty]).
class PhotoDuty {
  const PhotoDuty(this.fixture, this.ask);

  final Fixture fixture;
  final GroupPhotoAsk ask;

  FixtureSide get side =>
      ask.teamId == fixture.away.id ? fixture.away : fixture.home;

  /// "RUF v OJO"
  String get match => '${fixture.home.shortName} v ${fixture.away.shortName}';

  AppointedOfficial get commissioner =>
      AppointedOfficial(uid: ask.commissionerId, name: ask.commissionerName);

  DateTime get dueAt => SentReport.dueAt(fixture);
  bool isLate(DateTime now) => !now.isBefore(dueAt);
  bool isSoon(DateTime now) =>
      !isLate(now) && !now.isBefore(dueAt.subtract(ReportDuty.soon));

  /// "23 h left", "2 h late"
  String left(DateTime now) => leftOrLate(dueAt, now);

  /// "6 B. Otoo (OJO)"
  String get who =>
      '${ask.missing.map((p) => p.label).join(', ')} (${side.shortName})';

  /// The bell of whoever may send it: worked out in the app, never saved,
  /// like the reports' (4b2). Once the FA has a photo they go.
  List<AppNotification> reminders(DateTime now) {
    final due = '${formatShortDate(dueAt)}, ${formatTime(dueAt)}';
    final many = ask.missing.length > 1;
    return [
      for (final (kind, at, text) in [
        (
          NotificationKind.groupPhotoNeeded,
          ask.askedAt ?? fixture.kickoffAt!,
          "$match: $who. The face${many ? 's don\'t' : ' doesn\'t'} match "
              'the registered player${many ? 's' : ''}. Send the photo by '
              '$due.',
        ),
        (
          NotificationKind.groupPhotoDueSoon,
          dueAt.subtract(ReportDuty.soon),
          '$match: $who. Send it by ${formatTime(dueAt)}.',
        ),
        (
          NotificationKind.groupPhotoLate,
          dueAt,
          '$match: $who. It was due $due. You can still send it.',
        ),
      ])
        if (!now.isBefore(at)) _note(kind, at, text, 'person'),
    ];
  }

  /// The FA's bell.
  AppNotification? lateNote(DateTime now) => isLate(now)
      ? _note(
          NotificationKind.groupPhotoLateFa,
          dueAt,
          '$match: $who. It was due ${formatShortDate(dueAt)}, '
              '${formatTime(dueAt)}.',
          'fa',
        )
      : null;

  AppNotification _note(
    NotificationKind kind,
    DateTime at,
    String text,
    String audience,
  ) => AppNotification(
    id: '${kind.name}_${ask.id}',
    audience: audience,
    kind: kind,
    teamId: '',
    teamName: '',
    names: [text],
    count: 1,
    updatedAt: at,
    targetId: fixture.id,
  );

  /// The ones still owed in a match that has a kick-off, the most urgent
  /// first.
  static List<PhotoDuty> of(
    Iterable<GroupPhotoAsk> asks,
    Iterable<Fixture> fixtures,
  ) {
    final byId = {for (final f in fixtures) f.id: f};
    return [
      for (final a in asks)
        if (a.isAsked && !a.isDone)
          if (byId[a.fixtureId] case final f? when f.kickoffAt != null)
            PhotoDuty(f, a),
    ]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  }
}

/// One photo the FA has: `groupPhotos/{id}/photos/{photoId}`. Only the FA
/// and the person who sent it can open it.
class GroupPhoto {
  const GroupPhoto({
    required this.id,
    required this.url,
    required this.playerIds,
    required this.byName,
    required this.byCommissioner,
    required this.takenAt,
    this.fromGallery = false,
    this.sentAt,
  });

  final String id;
  final String url;
  final List<String> playerIds;
  final String byName;

  /// Or else the player's club.
  final bool byCommissioner;
  final DateTime takenAt;

  /// Chosen, not taken in the app: the app can't say when it was taken.
  final bool fromGallery;

  /// Null while it is still on its way.
  final DateTime? sentAt;
}
