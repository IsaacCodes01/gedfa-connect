import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/features/league/domain/pay_account.dart';
import 'package:gedfa_connect/features/settings/domain/help_contact.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

/// 4d1: when the chairman switched the commissioner's report on, and off
/// again. Both are the server's time.
class ReportSpell {
  const ReportSpell({this.from, this.until, this.on = true});

  final DateTime? from;
  final DateTime? until;

  /// The switch as it is now.
  final bool on;

  /// Was the switch on at [moment]? A match keeps what was true at its
  /// kick-off, whatever the chairman changes later (Isaac, 28 Dec 2026).
  bool coversAt(DateTime moment) =>
      from != null &&
      !moment.isBefore(from!) &&
      (until == null ? on : moment.isBefore(until!));

  static ReportSpell? fromMap(Object? data) => data is! Map
      ? null
      : ReportSpell(
          from: (data['from'] as Timestamp?)?.toDate(),
          until: (data['until'] as Timestamp?)?.toDate(),
          on: !data.containsKey('until'),
        );
}

/// `settings/league`: the FA's switches and numbers (2.13d).
/// Missing values use the defaults below, so the app works before the FA
/// has saved anything.
class LeagueSettings {
  const LeagueSettings({
    this.teamRegistrationOpen = true,
    this.playerRegistrationOpen = true,
    this.maxSquadSize = 30,
    this.matchdaySquad = 18,
    this.matchdaySubs = 5,
    this.minPlayers = 7,
    this.season = Season.defaultSeason,
    this.fee = Season.defaultFee,
    this.momoNumber = '',
    this.payAccount,
    this.contactPhone = '',
    this.contactWhatsApp = '',
    this.contactEmail = '',
    this.officePlace = '',
    this.officeDirections = '',
    this.officeDays = const [],
    this.officeOpens = 8 * 60,
    this.officeCloses = 17 * 60,
    this.commissionerOn = const {},
    this.commissionerSpells = const {},
    this.sheetPhotoOn = const {},
  });

  /// New clubs can send a registration.
  final bool teamRegistrationOpen;

  /// Teams can add new players.
  final bool playerRegistrationOpen;

  /// Most players per competition (squad).
  final int maxSquadSize;

  /// Starting 11 + substitutes on a team sheet (Phase 3): 18, so 7 on the
  /// bench (Isaac, 9 Nov 2026).
  final int matchdaySquad;

  /// Substitutions allowed in a match.
  final int matchdaySubs;

  /// Fewest players to start a match; the team sheet stays red until then.
  final int minPlayers;

  /// Chairman only: '2026-27'
  final String season;

  /// Chairman only: GH₵ per team per season.
  final int fee;

  /// Chairman only. Before BK GEDFA took MoMo; kept in the data for old
  /// records, no longer shown (Isaac, 22 Dec 2026).
  final String momoNumber;

  /// Chairman only (BK): GEDFA's bank account, where clubs pay. Null until
  /// the chairman sets it. Saved on its own ([LeagueSettingsRepository
  /// .savePayAccount]), never by the page's Save bar, so it is not in
  /// [toMap].
  final PayAccount? payAccount;

  // MS-d Help & contact (Isaac, 21 Dec 2026: the chairman fills them in;
  // GEDFA gives the real ones later). '' = not added yet.

  /// The FA office's phone ("024 123 4567").
  final String contactPhone;
  final String contactWhatsApp;
  final String contactEmail;

  /// "FA office, Apam"
  final String officePlace;

  /// "Near the district assembly"
  final String officeDirections;

  /// Days the office is open, 1 = Monday … 7 = Sunday; empty = hours not
  /// added yet.
  final List<int> officeDays;

  /// Opening and closing time, in minutes after midnight (480 = 8 am).
  final int officeOpens;
  final int officeCloses;

  /// Chairman only (4d1): where the commissioner's report is switched on.
  /// This is the switch; which matches owe one is [asksCommissionerReport].
  final Set<Competition> commissionerOn;

  /// When each of those switches was turned on and off, as saved
  /// (`commissionerReportSince`). Written by the repository with the
  /// server's time, never by [copyWith].
  final Map<Competition, ReportSpell> commissionerSpells;

  /// Chairman only (4b3, 4d1): where a referee must add a photo of the
  /// signed team sheet before sending the match report. Off: the signature
  /// in the app is enough (Isaac, 24 Dec 2026).
  final Set<Competition> sheetPhotoOn;

  /// Does a match of [category] that kicks off at [kickoffAt] need a
  /// commissioner's report?
  bool asksCommissionerReport(Competition category, DateTime kickoffAt) =>
      commissionerSpells[category]?.coversAt(kickoffAt) ?? false;

  /// The switches as [toMap] and the history name them.
  static String commissionerField(Competition c) => switch (c) {
    Competition.division => 'commissionerReportDivision',
    Competition.juvenile => 'commissionerReportJuvenile',
  };
  static String sheetPhotoField(Competition c) => switch (c) {
    Competition.division => 'sheetPhotoDivision',
    Competition.juvenile => 'sheetPhotoJuvenile',
  };

  /// The fields only the chairman may change.
  static const chairmanOnly = {
    'season',
    'fee',
    'momoNumber',
    'payAccount',
    'contactPhone',
    'contactWhatsApp',
    'contactEmail',
    'officePlace',
    'officeDirections',
    'officeDays',
    'officeOpens',
    'officeCloses',
    'commissionerReportDivision',
    'commissionerReportJuvenile',
    'sheetPhotoDivision',
    'sheetPhotoJuvenile',
  };

  /// Readable names, for the history and the bell.
  static const labels = {
    'teamRegistrationOpen': 'Team registration',
    'playerRegistrationOpen': 'Player registration',
    'maxSquadSize': 'Squad size',
    'matchdaySquad': 'Matchday squad',
    'matchdaySubs': 'Substitutions allowed',
    'minPlayers': 'Fewest players to start',
    'season': 'Season',
    'fee': 'Affiliation fee',
    'momoNumber': 'MoMo number',
    'payAccount': 'Payment account',
    'contactPhone': 'Office phone',
    'contactWhatsApp': 'WhatsApp',
    'contactEmail': 'Email',
    'officePlace': 'Office',
    'officeDirections': 'Directions',
    'officeDays': 'Office days',
    'officeOpens': 'Opens',
    'officeCloses': 'Closes',
    'commissionerReportDivision': "Commissioner's report, Division",
    'commissionerReportJuvenile': "Commissioner's report, Juvenile",
    'sheetPhotoDivision': 'Signed sheet photo, Division',
    'sheetPhotoJuvenile': 'Signed sheet photo, Juvenile',
    // Before 4d1 one switch for both; still in the old history
    'requireSheetPhoto': 'Signed sheet photo',
  };

  Map<String, Object> toMap() => {
    'teamRegistrationOpen': teamRegistrationOpen,
    'playerRegistrationOpen': playerRegistrationOpen,
    'maxSquadSize': maxSquadSize,
    'matchdaySquad': matchdaySquad,
    'matchdaySubs': matchdaySubs,
    'minPlayers': minPlayers,
    'season': season,
    'fee': fee,
    'momoNumber': momoNumber,
    'contactPhone': contactPhone,
    'contactWhatsApp': contactWhatsApp,
    'contactEmail': contactEmail,
    'officePlace': officePlace,
    'officeDirections': officeDirections,
    'officeDays': officeDays,
    'officeOpens': officeOpens,
    'officeCloses': officeCloses,
    for (final c in Competition.values) ...{
      commissionerField(c): commissionerOn.contains(c),
      sheetPhotoField(c): sheetPhotoOn.contains(c),
    },
  };

  /// The fields that differ from [before], as `{field: (from, to)}`.
  Map<String, ({Object from, Object to})> changesFrom(LeagueSettings before) {
    final old = before.toMap();
    return {
      for (final e in toMap().entries)
        if (!_same(old[e.key], e.value))
          e.key: (from: old[e.key]!, to: e.value),
    };
  }

  // Two lists with the same days are the same (== compares lists by who
  // they are, not by what is in them).
  static bool _same(Object? a, Object? b) =>
      a is List && b is List ? listEquals(a, b) : a == b;

  LeagueSettings copyWith({
    bool? teamRegistrationOpen,
    bool? playerRegistrationOpen,
    int? maxSquadSize,
    int? matchdaySquad,
    int? matchdaySubs,
    int? minPlayers,
    String? season,
    int? fee,
    String? momoNumber,
    String? contactPhone,
    String? contactWhatsApp,
    String? contactEmail,
    String? officePlace,
    String? officeDirections,
    List<int>? officeDays,
    int? officeOpens,
    int? officeCloses,
    Set<Competition>? commissionerOn,
    Set<Competition>? sheetPhotoOn,
  }) => LeagueSettings(
    teamRegistrationOpen: teamRegistrationOpen ?? this.teamRegistrationOpen,
    playerRegistrationOpen:
        playerRegistrationOpen ?? this.playerRegistrationOpen,
    maxSquadSize: maxSquadSize ?? this.maxSquadSize,
    matchdaySquad: matchdaySquad ?? this.matchdaySquad,
    matchdaySubs: matchdaySubs ?? this.matchdaySubs,
    minPlayers: minPlayers ?? this.minPlayers,
    season: season ?? this.season,
    fee: fee ?? this.fee,
    momoNumber: momoNumber ?? this.momoNumber,
    contactPhone: contactPhone ?? this.contactPhone,
    contactWhatsApp: contactWhatsApp ?? this.contactWhatsApp,
    contactEmail: contactEmail ?? this.contactEmail,
    officePlace: officePlace ?? this.officePlace,
    officeDirections: officeDirections ?? this.officeDirections,
    officeDays: officeDays ?? this.officeDays,
    officeOpens: officeOpens ?? this.officeOpens,
    officeCloses: officeCloses ?? this.officeCloses,
    commissionerOn: commissionerOn ?? this.commissionerOn,
    commissionerSpells: commissionerSpells,
    sheetPhotoOn: sheetPhotoOn ?? this.sheetPhotoOn,
    payAccount: payAccount,
  );

  factory LeagueSettings.fromMap(Map<String, dynamic>? data) {
    const d = LeagueSettings();
    int number(String key, int fallback) =>
        (data?[key] as num?)?.toInt() ?? fallback;
    final since = data?['commissionerReportSince'] as Map?;
    final spells = {
      for (final c in Competition.values)
        c: ?ReportSpell.fromMap(since?[c.name]),
    };
    return LeagueSettings(
      teamRegistrationOpen:
          data?['teamRegistrationOpen'] as bool? ?? d.teamRegistrationOpen,
      playerRegistrationOpen:
          data?['playerRegistrationOpen'] as bool? ?? d.playerRegistrationOpen,
      maxSquadSize: number('maxSquadSize', d.maxSquadSize),
      matchdaySquad: number('matchdaySquad', d.matchdaySquad),
      matchdaySubs: number('matchdaySubs', d.matchdaySubs),
      minPlayers: number('minPlayers', d.minPlayers),
      season: data?['season'] as String? ?? d.season,
      fee: number('fee', d.fee),
      momoNumber: data?['momoNumber'] as String? ?? d.momoNumber,
      payAccount: PayAccount.fromMap(data?['payAccount']),
      contactPhone: data?['contactPhone'] as String? ?? '',
      contactWhatsApp: data?['contactWhatsApp'] as String? ?? '',
      contactEmail: data?['contactEmail'] as String? ?? '',
      officePlace: data?['officePlace'] as String? ?? '',
      officeDirections: data?['officeDirections'] as String? ?? '',
      officeDays: [
        for (final day in data?['officeDays'] as List<dynamic>? ?? const [])
          if (day is num) day.toInt(),
      ]..sort(),
      officeOpens: number('officeOpens', d.officeOpens),
      officeCloses: number('officeCloses', d.officeCloses),
      commissionerSpells: spells,
      commissionerOn: {
        for (final e in spells.entries)
          if (e.value.on) e.key,
      },
      sheetPhotoOn: {
        for (final c in Competition.values)
          // The one switch from before 4d1 counts for both until each is set
          if ((data?[sheetPhotoField(c)] ?? data?['requireSheetPhoto']) == true)
            c,
      },
    );
  }
}

/// "Open" / "Closed", "30", "GH₵ 1,000": a value as people read it.
String settingText(String field, Object value) => switch (value) {
  bool on
      when field == 'requireSheetPhoto' ||
          field.startsWith('sheetPhoto') ||
          field.startsWith('commissionerReport') =>
    on ? 'on' : 'off',
  bool open => open ? 'open' : 'closed',
  // BK: the payment account ("GCB Bank · 1441 0001 2345 6")
  Map<dynamic, dynamic> map => PayAccount.fromMap(map)?.shortText ?? 'not set',
  List<dynamic> days =>
    days.isEmpty
        ? 'not set'
        : daysText([for (final d in days) (d as num).toInt()]),
  int minutes when field == 'officeOpens' || field == 'officeCloses' =>
    clockText(minutes),
  String s when s.isEmpty => 'not set',
  int n when field == 'fee' => cedis(n),
  String s when field == 'season' => Season.label(s),
  _ => value.toString(),
};
