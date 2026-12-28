import 'package:gedfa_connect/core/constants/kit_colors.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/player_checks/domain/player_check.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';

/// A small table: its title and its rows.
typedef FactGroup = (String title, List<(String, String)> rows);

/// What the app fills in by itself in the commissioner's report (4d3): the
/// match, the officials, both sheets, the result, and what Check players
/// found. Worked out each time, never saved.
class CommissionerFacts {
  const CommissionerFacts({
    required this.fixture,
    this.officials,
    this.sheets = const {},
    this.checks,
    this.refereeReport,
    this.isLocked = false,
    this.failed = false,
    this.reportFailed = false,
    this.byReferee = false,
  });

  final Fixture fixture;
  final MatchOfficials? officials;

  /// Team ID → its saved sheet (null = none saved); readable from the lock.
  /// A team that isn't here hasn't been read yet.
  final Map<String, TeamSheet?> sheets;
  final bool isLocked;

  /// A sheet or the players check couldn't be read: say so, with Try again.
  final bool failed;
  final MatchPlayerChecks? checks;

  /// As soon as the referee has sent it (4d4).
  final MatchReport? refereeReport;

  /// It was sent, but couldn't be read.
  final bool reportFailed;

  /// The referee fills it in themselves: no commissioner (4d8).
  final bool byReferee;

  List<FixtureSide> get _sides => [fixture.home, fixture.away];

  List<FactGroup> get groups => [
    (
      'The match',
      [
        (
          'Competition',
          '${fixture.ageGroup == null ? fixture.category.label : 'Juvenile ${fixture.ageGroup!.label}'}'
              ', Matchday ${fixture.round}',
        ),
        if (fixture.kickoffAt case final at?) ...[
          ('Date', '${formatShortDate(at)} ${at.toLocal().year}'),
          ('Ground', fixture.venue),
          ('Kick-off', formatTime(at)),
        ],
        ('Home', '${fixture.home.name}, ${_kit(fixture.kits.home)}'),
        ('Away', '${fixture.away.name}, ${_kit(fixture.kits.away)}'),
      ],
    ),
    (
      'Match officials',
      [
        for (final (label, places) in const [
          ('Referee', [OfficialPlace.referee]),
          ('Assistants', [OfficialPlace.assistant1, OfficialPlace.assistant2]),
          ('4th official', [OfficialPlace.fourth]),
        ])
          (
            label,
            switch ([for (final p in places) ?officials?[p]?.name]) {
              [] => 'None',
              final names => names.join(', '),
            },
          ),
      ],
    ),
    (
      'Team sheets',
      [
        for (final side in _sides)
          (
            side.name,
            switch (sheets[side.id]) {
              _ when !isLocked =>
                'Opens at ${formatTime(fixture.lockedViewsAt!)}',
              null when !sheets.containsKey(side.id) =>
                failed ? "Couldn't open it" : 'Opening…',
              null => 'No sheet saved',
              final s =>
                '${s.starters.length} and ${s.bench.length} '
                    '${s.bench.length == 1 ? 'reserve' : 'reserves'}, '
                    '${s.officials.length} '
                    '${s.officials.length == 1 ? 'official' : 'officials'}',
            },
          ),
      ],
    ),
  ];

  static String _kit(KitChoice choice) => choice.kit.photos != null
      ? choice.slot.label.toLowerCase()
      : kitColorName(choice.kit.primary).toLowerCase();

  /// The score, the cards and the substitutions, as soon as the referee has
  /// sent the report.
  List<(String, String)> get result {
    final r = fixture.result;
    if (r == null) return const [];
    final report = refereeReport;
    final half = report?.score(upTo: MatchClock.of(fixture).half);
    return [
      (
        'Score',
        '${scoreText(r.score)}'
            '${half == null ? '' : ' (half-time ${half.$1}–${half.$2})'}',
      ),
      if (report != null) ...[
        ('Cards', _cards(report)),
        ('Substitutions', _subs(report)),
      ],
    ];
  }

  /// Said under the result while something is still to come.
  String? get waiting {
    if (refereeReport != null) return null;
    if (fixture.result != null) {
      return reportFailed
          ? null
          : "Getting the cards and substitutions from the referee's report…";
    }
    final who = byReferee
        ? 'you send'
        : '${officials?[OfficialPlace.referee]?.name ?? 'the referee'} sends';
    return 'It comes by itself when $who the match report. You can fill '
        'in everything else now.';
  }

  /// "OJO 4: yellow, then red. RUF Kofi Badu: yellow"
  String _cards(MatchReport r) {
    final people = <(String, String), List<String>>{};
    for (final e in r.timeline) {
      if (!e.isCard) continue;
      people
          .putIfAbsent((e.teamId, e.playerId), () => [])
          .add(e.card == CardColour.red ? 'red' : 'yellow');
    }
    if (people.isEmpty) return 'None';
    return [
      for (final MapEntry(key: (team, id), value: cards) in people.entries)
        '${_short(team)} '
            '${r.squad(team).player(id)?.number ?? r.personText(team, id)}: '
            '${cards.join(', then ')}',
    ].join('. ');
  }

  /// "RUF 3, OJO 2 and 1 concussion"
  String _subs(MatchReport r) => [
    for (final side in _sides)
      '${side.shortName} ${r.subsUsed(side.id)}'
          '${r.concussionSub(side.id) == null ? '' : ' and 1 concussion'}',
  ].join(', ');

  String _short(String teamId) => _sides
      .firstWhere((s) => s.id == teamId, orElse: () => fixture.home)
      .shortName;

  // ---------- Check players ----------

  CheckSummary checkOf(FixtureSide side) {
    final sheet = sheets[side.id];
    return CheckSummary.of(
      sheet == null ? const [] : CheckLine.forSheet(sheet, fixture),
      checks,
    );
  }

  /// One club's line for the FA: "14 match, 1 doesn't, 1 absent", and who.
  /// [photos]: the players with a group photo (4d7), null = not known.
  ReadLine checkRead(FixtureSide side, {Set<String>? photos}) {
    final c = checkOf(side);
    final wrong = c.mismatches.length;
    final unchecked = c.total - c.checked;
    return (
      title: side.name,
      help: null,
      value: c.total == 0
          ? 'No sheet saved'
          : c.checked == 0
          ? 'Not checked'
          : [
              '${c.matched} match',
              if (wrong > 0) "$wrong ${wrong == 1 ? "doesn't" : "don't"}",
              if (c.absent > 0) '${c.absent} absent',
              if (unchecked > 0) '$unchecked not checked',
            ].join(', '),
      tone: c.total == 0 || c.checked == 0
          ? null
          : wrong > 0
          ? AnswerTone.bad
          : unchecked > 0
          ? AnswerTone.fair
          : AnswerTone.good,
      note: [
        for (final (i, (line, note)) in c.mismatches.indexed)
          (
            '${i == 0 ? '' : '\n'}${line.number ?? ''} ${line.name}: face '
                "doesn't match the registered player"
                '${(note ?? '').isEmpty ? '.' : ' ("$note").'}'
                '${photos == null
                    ? ''
                    : photos.contains(line.playerId)
                    ? ' Group photo sent.'
                    : ' No group photo yet.'}',
            false,
          ),
      ],
    );
  }

  /// Everyone whose face doesn't match, home first.
  List<(FixtureSide, CheckLine)> get mismatches => [
    for (final side in _sides)
      for (final (line, _) in checkOf(side).mismatches) (side, line),
  ];

  /// "32 of 32 checked, 1 doesn't match"
  String get checkedText {
    final (done, total) = checked;
    return [
      '$done of $total checked',
      if (mismatches.isNotEmpty) _wrong,
    ].join(', ');
  }

  (int, int) get checked {
    final all = [for (final s in _sides) checkOf(s)];
    return (
      all.fold(0, (n, c) => n + c.checked),
      all.fold(0, (n, c) => n + c.total),
    );
  }

  String get _wrong {
    final n = mismatches.length;
    return "$n ${n == 1 ? "doesn't" : "don't"} match";
  }

  /// Under "Player check" in the list of sections.
  String get checkLine {
    if (failed) return "Couldn't open it. Tap to try again";
    if (!isLocked) return 'Fills in by itself from Check players';
    final (done, total) = checked;
    return [
      'Filled in by itself',
      if (done < total) '$done of $total checked',
      if (mismatches.isNotEmpty) _wrong,
    ].join(' · ');
  }
}

/// What the home club says about [ask] ("Akosua Badu, nurse, 024 555
/// 0143"), or '' when it hasn't said; null = a question it isn't asked.
String? clubSays(Ask ask, HomeGround? ground) {
  String line(String? text) => (text ?? '').replaceAll('\n', ', ');
  return switch (ask) {
    Ask.vehicle => switch (ground?.vehicle) {
      UsualVehicle.ambulance => 'An ambulance',
      UsualVehicle.standby => 'A standby vehicle',
      UsualVehicle.none => 'None',
      null => '',
    },
    Ask.medic => line(ground?.medic),
    Ask.medicalRoom => switch (ground?.medicalRoom) {
      MedicalRoom.couch => 'Yes, with an examination couch',
      MedicalRoom.noCouch => 'Yes, with no couch',
      MedicalRoom.none => 'None',
      null => '',
    },
    Ask.pitch => ground?.pitch?.label ?? '',
    Ask.security => line(ground?.security),
    _ => null,
  };
}

String _groundKey(String venue) =>
    venue.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Is [f] on the home club's own ground? The club's facts are about that
/// one only (Isaac, 28 Dec 2026). [ownGround] is its name (4d4); a club
/// that hasn't saved its ground since then has none here, and then
/// [isUsualGround] is the best guess.
bool isOwnGround(Fixture f, String? ownGround, Iterable<Fixture> season) =>
    (ownGround ?? '').trim().isEmpty
    ? isUsualGround(f, season)
    : _groundKey(ownGround!) == _groundKey(f.venue);

/// Where the club plays its home matches this [season]: no other ground
/// more often than this one.
bool isUsualGround(Fixture f, Iterable<Fixture> season) {
  const key = _groundKey;
  final counts = <String, int>{};
  for (final other in season) {
    if (other.home.id != f.home.id || other.isCancelled) continue;
    if (other.id == f.id || other.venue.trim().isEmpty) continue;
    counts.update(key(other.venue), (n) => n + 1, ifAbsent: () => 1);
  }
  final here = (counts[key(f.venue)] ?? 0) + 1;
  return counts.values.every((n) => n <= here);
}
