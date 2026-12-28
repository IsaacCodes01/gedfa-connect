import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_clock.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/match_reports/domain/report_end.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// How an answer looks: green, gold or red.
enum AnswerTone { good, fair, bad }

/// Every answer the commissioner can tap. Saved by its name.
enum Answer {
  yes('Yes'),
  no('No', AnswerTone.bad),
  present('Present'),
  notThere('Not there', AnswerTone.bad),
  onTime('On time'),
  late('Late', AnswerTone.fair),
  absent('Absent', AnswerTone.bad),
  veryGood('Very good'),
  good('Good'),
  fair('Fair', AnswerTone.fair),
  poor('Poor', AnswerTone.bad),

  // A protest before the match, from which club
  none('None'),
  home('Home', AnswerTone.bad),
  away('Away', AnswerTone.bad),
  both('Both', AnswerTone.bad),

  ambulance('Ambulance with crew'),
  standby('Standby vehicle'),

  // Anything unusual?
  nothing('No'),
  stopped('Stopped', AnswerTone.bad),
  abandoned('Abandoned', AnswerTone.bad),
  crowdTrouble('Crowd trouble', AnswerTone.bad);

  const Answer(this.label, [this.tone = AnswerTone.good]);

  final String label;
  final AnswerTone tone;

  /// Something went wrong: say what happened.
  bool get isBad => tone == AnswerTone.bad;

  static const _yesNo = [yes, no];
  static const _there = [present, notThere];
  static const _meeting = [onTime, late, absent];
  static const _three = [good, fair, poor];
  static const _four = [veryGood, good, fair, poor];
  static const _protest = [none, home, away, both];
  static const _unusual = [nothing, stopped, abandoned, crowdTrouble];
}

/// The nine sections (mockup 4d-commissioner-form.html, FM1 A).
enum ReportSection {
  arrival('Arrival and meeting'),
  players('Player check'),
  protests('Protests'),
  medical('Medical and safety'),
  pitch('Pitch and equipment'),
  security('Security and crowd'),
  match('The match'),
  assessment('Assessment'),
  notes('Extra notes');

  const ReportSection(this.title);

  final String title;

  /// "Section 4 of 9"
  int get number => index + 1;

  ReportSection? get next =>
      index + 1 < values.length ? values[index + 1] : null;

  /// Counted in "3 of 8 sections done": the extra notes are never owed.
  static final counted = [...values]..remove(notes);
}

enum AskKind { choice, time, number, note }

/// Every question, saved by its name.
enum Ask {
  arrivedAt(AskKind.time),
  meetingAt(AskKind.time),
  homeMeeting(AskKind.choice, Answer._meeting),
  awayMeeting(AskKind.choice, Answer._meeting),
  homeKits(AskKind.choice, Answer._yesNo),
  awayKits(AskKind.choice, Answer._yesNo),
  balls(AskKind.choice, Answer._yesNo),
  protest(AskKind.choice, Answer._protest),
  vehicle(AskKind.choice, Answer._there),
  medic(AskKind.choice, Answer._there),
  medicalRoom(AskKind.choice, Answer._there),
  firstAid(AskKind.choice, Answer._there),
  aed(AskKind.choice, Answer._there),
  contacts(AskKind.choice, Answer._there),
  pitch(AskKind.choice, Answer._three),
  lines(AskKind.choice, Answer._yesNo),
  nets(AskKind.choice, Answer._yesNo),
  flags(AskKind.choice, Answer._yesNo),
  benches(AskKind.choice, Answer._yesNo),
  security(AskKind.choice, Answer._there),
  crowd(AskKind.number),
  spectators(AskKind.choice, Answer._three),
  incidents(AskKind.note),
  kickOff(AskKind.time),
  whyLate(AskKind.note),
  halfTime(AskKind.time),
  secondHalf(AskKind.time),
  unusual(AskKind.choice, Answer._unusual),
  referee(AskKind.choice, Answer._four),
  assistant1(AskKind.choice, Answer._four),
  assistant2(AskKind.choice, Answer._four),
  fourth(AskKind.choice, Answer._four),
  control(AskKind.choice, Answer._four),
  extra(AskKind.note),

  // Only asked when the vehicle is there; they belong to [vehicle]
  vehicleType(AskKind.choice, [Answer.ambulance, Answer.standby]),
  vehicleArrived(AskKind.time),
  vehicleLeft(AskKind.time),
  vehicleWhy(AskKind.note),
  vehicleBack(AskKind.time);

  const Ask(this.kind, [this.options = const []]);

  final AskKind kind;
  final List<Answer> options;

  /// GFA medical rules: without these the match should not start.
  bool get isCritical => this == vehicle || this == medic;

  /// The official this question rates.
  OfficialPlace? get place => switch (this) {
    referee => OfficialPlace.referee,
    assistant1 => OfficialPlace.assistant1,
    assistant2 => OfficialPlace.assistant2,
    fourth => OfficialPlace.fourth,
    _ => null,
  };

  /// The same moment in the referee's report.
  ReportTime? get refereeTime => switch (this) {
    kickOff => ReportTime.kickOff,
    halfTime => ReportTime.halfTime,
    secondHalf => ReportTime.secondHalf,
    _ => null,
  };
}

/// What the match commissioner wrote: a draft on their own phone (4d3),
/// then signed and sent to GEDFA (4d4).
class CommissionerReport {
  const CommissionerReport({
    this.answers = const {},
    this.times = const {},
    this.notes = const {},
    this.rated = const {},
    this.crowd,
    this.plate = '',
    this.left = false,
    this.notBack = false,
    this.savedAt,
    this.names = const {},
    this.signedAt,
    this.signedBy,
  });

  final Map<Ask, Answer> answers;
  final Map<Ask, DateTime> times;

  /// What happened, for a bad answer; or the whole answer of a note.
  final Map<Ask, String> notes;

  /// Who was rated (uid). When the FA appoints someone else, the old rating
  /// must not become the new person's.
  final Map<Ask, String> rated;

  /// About how many people watched.
  final int? crowd;

  /// The vehicle's number plate, "GR 1234-24"; may be empty.
  final String plate;

  /// The vehicle left during the match, and never came back.
  final bool left;
  final bool notBack;
  final DateTime? savedAt;

  /// The names of the people [rated], kept with the signature: the FA may
  /// appoint someone else later.
  final Map<Ask, String> names;

  /// Signed, and by whom: locked, on its way to GEDFA.
  final DateTime? signedAt;
  final String? signedBy;

  CommissionerReport signed(DateTime at, String by) =>
      fromMap({...toMap(), 'signedAt': at.toIso8601String(), 'signedBy': by})!;

  CommissionerReport withoutSignature() => fromMap(
    toMap()
      ..remove('signedAt')
      ..remove('signedBy'),
  )!;

  static const minNote = 4;
  static const maxNote = 500;
  static const maxPlate = 12;

  /// A tap on an answer; null takes it back. A note about a bad answer goes
  /// with it, unless the new one is bad too.
  CommissionerReport answer(Ask ask, Answer? value, {String? uid}) => _copy(
    answers: _with(answers, ask, value),
    rated: _with(rated, ask, value == null ? null : uid),
    notes: value != null && value.isBad && rated[ask] == uid
        ? notes
        : _with(notes, ask, null),
  );

  CommissionerReport time(Ask ask, DateTime? at) =>
      _copy(times: _with(times, ask, at));

  CommissionerReport note(Ask ask, String text) =>
      _copy(notes: _with(notes, ask, text.trim().isEmpty ? null : text.trim()));

  CommissionerReport withCrowd(int? people) => _copy(crowd: () => people);
  CommissionerReport withPlate(String text) => _copy(plate: text);
  CommissionerReport withLeft(bool value) => _copy(left: value);
  CommissionerReport withNotBack(bool value) => _copy(notBack: value);
  CommissionerReport saved(DateTime at) => _copy(savedAt: at);

  static Map<Ask, T> _with<T extends Object>(Map<Ask, T> m, Ask ask, T? v) => {
    for (final e in m.entries)
      if (e.key != ask) e.key: e.value,
    ask: ?v,
  };

  CommissionerReport _copy({
    Map<Ask, Answer>? answers,
    Map<Ask, DateTime>? times,
    Map<Ask, String>? notes,
    Map<Ask, String>? rated,
    int? Function()? crowd,
    String? plate,
    bool? left,
    bool? notBack,
    DateTime? savedAt,
  }) => CommissionerReport(
    answers: answers ?? this.answers,
    times: times ?? this.times,
    notes: notes ?? this.notes,
    rated: rated ?? this.rated,
    crowd: crowd == null ? this.crowd : crowd(),
    plate: plate ?? this.plate,
    left: left ?? this.left,
    notBack: notBack ?? this.notBack,
    savedAt: savedAt ?? this.savedAt,
    names: names,
    signedAt: signedAt,
    signedBy: signedBy,
  );

  Map<String, dynamic> toMap() => {
    'answers': {for (final e in answers.entries) e.key.name: e.value.name},
    'times': {
      for (final e in times.entries) e.key.name: e.value.toIso8601String(),
    },
    'notes': {for (final e in notes.entries) e.key.name: e.value},
    'rated': {for (final e in rated.entries) e.key.name: e.value},
    'crowd': ?crowd,
    if (plate.isNotEmpty) 'plate': plate,
    if (left) 'left': true,
    if (notBack) 'notBack': true,
    'savedAt': ?savedAt?.toIso8601String(),
    if (names.isNotEmpty)
      'names': {for (final e in names.entries) e.key.name: e.value},
    'signedAt': ?signedAt?.toIso8601String(),
    'signedBy': ?signedBy,
  };

  /// Leaves out what it doesn't know (an older or newer app's draft).
  static CommissionerReport? fromMap(Object? m) {
    if (m is! Map) return null;
    final asks = Ask.values.asNameMap(), known = Answer.values.asNameMap();
    Map<Ask, T> read<T extends Object>(String key, T? Function(Object?) of) => {
      if (m[key] case final Map<dynamic, dynamic> part)
        for (final e in part.entries) ?asks[e.key]: ?of(e.value),
    };
    return CommissionerReport(
      answers: read('answers', (v) => known[v]),
      times: read('times', (v) => DateTime.tryParse('$v')),
      notes: read('notes', (v) => v is String ? v : null),
      rated: read('rated', (v) => v is String ? v : null),
      crowd: m['crowd'] as int?,
      plate: m['plate'] as String? ?? '',
      left: m['left'] == true,
      notBack: m['notBack'] == true,
      savedAt: DateTime.tryParse('${m['savedAt']}'),
      names: read('names', (v) => v is String ? v : null),
      signedAt: DateTime.tryParse('${m['signedAt']}'),
      signedBy: m['signedBy'] as String?,
    );
  }
}

/// One line of the signed page: the question, its answer, and what happened.
typedef PaperLine = ({String title, String value, String? note, bool bad});

/// One answer as the FA reads it (4d5). [tone] null = a time or a number.
typedef ReadLine = ({
  String title,
  String? help,
  String value,
  AnswerTone? tone,

  /// What happened, in pieces; the ones marked true are a warning.
  List<(String, bool)> note,
});

/// The report next to its match: which questions there are, what they say,
/// what is still missing and what went wrong. Nothing of this is saved.
class CommissionerForm {
  const CommissionerForm({
    required this.fixture,
    required this.report,
    this.officials,
    this.writerUid,
    this.refereeReport,
  });

  final Fixture fixture;
  final CommissionerReport report;
  final MatchOfficials? officials;

  /// Whoever fills it in never rates themselves.
  final String? writerUid;

  /// The referee's report, once it may be read: it gives the match's times.
  final MatchReport? refereeReport;

  /// It opens this long before kick-off (Isaac, 28 Dec 2026).
  static const opensBefore = Duration(hours: 2);

  /// Players warm up from about this long before kick-off.
  static const warmUp = Duration(minutes: 30);

  static DateTime? opensAt(Fixture f) => f.kickoffAt?.subtract(opensBefore);

  static bool isOpen(Fixture f, DateTime now) {
    final at = opensAt(f);
    return f.isScheduled && at != null && !now.isBefore(at);
  }

  /// A signed report, drawn from what is in it: whoever was rated then,
  /// whatever the FA changed since.
  factory CommissionerForm.signed(Fixture fixture, CommissionerReport report) =>
      CommissionerForm(
        fixture: fixture,
        report: report,
        officials: MatchOfficials(
          fixtureId: fixture.id,
          places: {
            for (final MapEntry(key: ask, value: uid) in report.rated.entries)
              ?ask.place: AppointedOfficial(
                uid: uid,
                name: report.names[ask] ?? ask.place!.label,
              ),
          },
        ),
      );

  /// Sent after the match: its two halves and the break have passed, the
  /// referee has sent the match report, or it was abandoned.
  bool canSend(DateTime now) {
    final kickoff = fixture.kickoffAt;
    if (kickoff == null || !fixture.isScheduled || now.isBefore(kickoff)) {
      return false;
    }
    return fixture.result != null ||
        answer(Ask.unusual) == Answer.abandoned ||
        !now.isBefore(
          kickoff.add(Duration(minutes: MatchClock.of(fixture).half * 2 + 15)),
        );
  }

  // ---------- The questions ----------

  List<Ask> asks(ReportSection section) => switch (section) {
    ReportSection.arrival => const [
      Ask.arrivedAt,
      Ask.meetingAt,
      Ask.homeMeeting,
      Ask.awayMeeting,
      Ask.homeKits,
      Ask.awayKits,
      Ask.balls,
    ],
    ReportSection.players => const [],
    ReportSection.protests => const [Ask.protest],
    ReportSection.medical => const [
      Ask.vehicle,
      Ask.medic,
      Ask.medicalRoom,
      Ask.firstAid,
      Ask.aed,
      Ask.contacts,
    ],
    ReportSection.pitch => const [
      Ask.pitch,
      Ask.lines,
      Ask.nets,
      Ask.flags,
      Ask.benches,
    ],
    ReportSection.security => const [
      Ask.security,
      Ask.crowd,
      Ask.spectators,
      Ask.incidents,
    ],
    ReportSection.match => [
      Ask.kickOff,
      if (minutesLate > 0) Ask.whyLate,
      Ask.halfTime,
      Ask.secondHalf,
      Ask.unusual,
    ],
    ReportSection.assessment => [
      for (final a in const [
        Ask.referee,
        Ask.assistant1,
        Ask.assistant2,
        Ask.fourth,
      ])
        if (_rates(a)) a,
      Ask.control,
    ],
    ReportSection.notes => const [Ask.extra],
  };

  AppointedOfficial? _official(Ask ask) => officials?[ask.place!];

  bool _rates(Ask ask) {
    final who = _official(ask);
    return who != null &&
        who.uid != writerUid &&
        // Someone who wasn't there can't be rated
        !(ask == Ask.fourth && officials!.isFourthAbsent);
  }

  /// Whom [ask] rates, to save with the answer.
  String? ratedUid(Ask ask) => ask.place == null ? null : _official(ask)?.uid;

  String title(Ask ask) => switch (ask) {
    Ask.arrivedAt => 'You arrived',
    Ask.meetingAt => 'The meeting started',
    Ask.homeMeeting => '${fixture.home.name} at the meeting',
    Ask.awayMeeting => '${fixture.away.name} at the meeting',
    Ask.homeKits => '${fixture.home.name} showed its registered kits',
    Ask.awayKits => '${fixture.away.name} showed its registered kits',
    Ask.balls => 'The match balls are OK',
    Ask.protest => 'Any protest before the match?',
    Ask.vehicle => 'Ambulance or standby vehicle',
    Ask.medic => 'Qualified medic or paramedic',
    Ask.medicalRoom => 'Medical room',
    Ask.firstAid => 'First aid box',
    Ask.aed => 'AED (defibrillator)',
    Ask.contacts => 'Emergency contact list',
    Ask.pitch => 'Condition of the pitch',
    Ask.lines => 'Lines marked',
    Ask.nets => 'Goal nets',
    Ask.flags => 'Corner flags',
    Ask.benches => 'Benches and technical area',
    Ask.security => 'Police or security',
    Ask.crowd => 'People watching, about',
    Ask.spectators => 'How the spectators behaved',
    Ask.incidents => 'Incidents',
    Ask.kickOff => 'Kick-off',
    Ask.whyLate => 'Why it started late',
    Ask.halfTime => 'Half-time',
    Ask.secondHalf => 'Second half',
    Ask.unusual => 'Anything unusual?',
    Ask.referee ||
    Ask.assistant1 ||
    Ask.assistant2 ||
    Ask.fourth => _official(ask)?.name ?? ask.place!.label,
    Ask.control => 'Control and organisation of the match',
    Ask.extra => 'Anything else for the FA?',
    Ask.vehicleType => 'Which one',
    Ask.vehicleArrived => 'It arrived',
    Ask.vehicleLeft => 'It left',
    Ask.vehicleWhy => 'Why it left',
    Ask.vehicleBack => 'It came back',
  };

  /// The small grey line under the question.
  String? help(Ask ask) => switch (ask) {
    Ask.vehicle => 'For the whole match, with its crew',
    Ask.whyLate =>
      '$minutesLate ${minutesLate == 1 ? 'minute' : 'minutes'} after '
          '${formatTime(fixture.kickoffAt!)}',
    _ when isFromReferee(ask) => "From the referee's report",
    _ => ask.place?.label,
  };

  /// "OJO" for a protest by the away team.
  String label(Answer a) => switch (a) {
    Answer.home => fixture.home.shortName,
    Answer.away => fixture.away.shortName,
    _ => a.label,
  };

  // ---------- The answers ----------

  Answer? answer(Ask ask) =>
      report.rated[ask] == ratedUid(ask) ? report.answers[ask] : null;

  String? note(Ask ask) =>
      report.rated[ask] == ratedUid(ask) ? report.notes[ask] : null;

  /// What the commissioner set, else what the referee wrote.
  DateTime? time(Ask ask) =>
      report.times[ask] ?? refereeReport?.end.times[ask.refereeTime];

  bool isFromReferee(Ask ask) =>
      report.times[ask] == null &&
      refereeReport?.end.times[ask.refereeTime] != null;

  /// How many minutes after the planned time it kicked off.
  int get minutesLate {
    final planned = fixture.kickoffAt, real = time(Ask.kickOff);
    return planned == null || real == null
        ? 0
        : real.difference(planned).inMinutes;
  }

  bool get isVehicleLate {
    final planned = fixture.kickoffAt, at = time(Ask.vehicleArrived);
    return planned != null &&
        at != null &&
        at.isAfter(planned.subtract(warmUp));
  }

  /// Why a time can't be right.
  String? timeProblem(Ask ask) {
    final at = time(ask);
    if (at == null) return null;
    bool before(Ask other) => time(other)?.isAfter(at) ?? false;
    return switch (ask) {
      Ask.halfTime when before(Ask.kickOff) => 'This is before the kick-off',
      Ask.secondHalf when before(Ask.kickOff) => 'This is before the kick-off',
      Ask.secondHalf when before(Ask.halfTime) => 'This is before half-time',
      Ask.vehicleLeft when before(Ask.vehicleArrived) =>
        'This is before it arrived',
      Ask.vehicleBack when before(Ask.vehicleLeft) => 'This is before it left',
      _ => null,
    };
  }

  bool isOptional(Ask ask) => switch (ask) {
    Ask.incidents || Ask.extra => true,
    // A match that stopped may never have had them
    Ask.halfTime || Ask.secondHalf => const {
      Answer.stopped,
      Answer.abandoned,
    }.contains(answer(Ask.unusual)),
    Ask.kickOff => answer(Ask.unusual) == Answer.abandoned,
    _ => false,
  };

  bool _hasTime(Ask ask) => time(ask) != null && timeProblem(ask) == null;

  bool isAnswered(Ask ask) => switch (ask.kind) {
    AskKind.time =>
      timeProblem(ask) == null && (time(ask) != null || isOptional(ask)),
    AskKind.number => report.crowd != null,
    AskKind.note => note(ask) != null || isOptional(ask),
    AskKind.choice => switch (answer(ask)) {
      null => false,
      final a when a.isBad => note(ask) != null,
      _ => ask != Ask.vehicle || _vehicleDone,
    },
  };

  bool get _vehicleDone =>
      answer(Ask.vehicleType) != null &&
      _hasTime(Ask.vehicleArrived) &&
      (!report.left ||
          (_hasTime(Ask.vehicleLeft) &&
              note(Ask.vehicleWhy) != null &&
              (report.notBack || _hasTime(Ask.vehicleBack))));

  // ---------- To sign ----------

  /// The questions that belong to a vehicle that is there.
  List<Ask> get _vehicleAsks => [
    if (answer(Ask.vehicle) == Answer.present) ...[
      Ask.vehicleType,
      Ask.vehicleArrived,
      if (report.left) ...[
        Ask.vehicleLeft,
        Ask.vehicleWhy,
        if (!report.notBack) Ask.vehicleBack,
      ],
    ],
  ];

  /// What is signed and sent: only what is asked now, with the times that
  /// came from the referee and the names of the rated officials written in.
  CommissionerReport get whole {
    final all = [...ReportSection.values.expand(asks), ..._vehicleAsks];
    final there = answer(Ask.vehicle) == Answer.present;
    return CommissionerReport(
      answers: {for (final a in all) a: ?answer(a)},
      times: {
        for (final a in all)
          if (a.kind == AskKind.time) a: ?time(a),
      },
      notes: {for (final a in all) a: ?note(a)},
      rated: {
        for (final a in all)
          if (answer(a) != null) a: ?ratedUid(a),
      },
      names: {
        for (final a in all)
          if (a.place != null && answer(a) != null) a: ?_official(a)?.name,
      },
      crowd: report.crowd,
      plate: there ? report.plate.trim() : '',
      left: there && report.left,
      notBack: there && report.left && report.notBack,
      savedAt: report.savedAt,
    );
  }

  /// The section as it is read on the signed page.
  List<PaperLine> lines(ReportSection section) => [
    for (final a in asks(section)) ...[
      switch (a.kind) {
        AskKind.note => (
          title: a == Ask.extra ? '' : title(a),
          value: note(a) == null ? 'None' : '',
          note: note(a),
          bad: false,
        ),
        AskKind.choice => (
          title: a.place == null ? title(a) : '${title(a)}, ${a.place!.label}',
          value: answer(a) == null ? '–' : label(answer(a)!),
          note: note(a),
          bad: answer(a)?.isBad ?? false,
        ),
        _ => (
          title: _readTitle(a),
          value: a.kind == AskKind.number
              ? '${report.crowd ?? '–'}'
              : _clock(a),
          note: null,
          bad: false,
        ),
      },
      if (a == Ask.vehicle)
        for (final v in _vehicleAsks)
          if (v != Ask.vehicleWhy)
            (
              title: title(v),
              value: v == Ask.vehicleType
                  ? [
                      if (answer(v) case final which?) which.label,
                      if (report.plate.trim().isNotEmpty) report.plate.trim(),
                    ].join(', ')
                  : _clock(v),
              note: switch (v) {
                Ask.vehicleLeft => [
                  ?note(Ask.vehicleWhy),
                  if (report.notBack) "It didn't come back.",
                ].join(' '),
                Ask.vehicleArrived when isVehicleLate =>
                  'After the warm-up began',
                _ => null,
              },
              bad: false,
            ),
    ],
  ];

  /// "You arrived" is the writer's own word; the FA reads it too.
  String _readTitle(Ask a) =>
      a == Ask.arrivedAt ? 'The commissioner arrived' : title(a);

  // ---------- The FA reads it (4d5, mockup FM5) ----------

  /// What went wrong or came late, and always the vehicle.
  bool _comesFirst(Ask a) =>
      a == Ask.vehicle ||
      (a.kind == AskKind.choice &&
          ((answer(a)?.isBad ?? false) || answer(a) == Answer.late));

  /// "Look at these first"
  List<ReadLine> get lookFirst => [
    for (final a in ReportSection.values.expand(asks))
      if (_comesFirst(a)) _read(a),
  ];

  /// The rest of [section]; empty = all of it is above.
  List<ReadLine> rest(ReportSection section) => [
    for (final a in asks(section))
      if (!_comesFirst(a)) _read(a),
  ];

  /// "Condition of the pitch: Poor", for the lists; empty = nothing poor.
  List<String> get poor => [
    for (final a in ReportSection.values.expand(asks))
      if (answer(a) case final Answer bad when bad.isBad)
        '${title(a).replaceAll('?', '')}: ${label(bad)}',
  ];

  ReadLine _read(Ask a) {
    final said = note(a);
    final given = answer(a);
    return (
      title: a == Ask.extra ? '' : _readTitle(a),
      help: a.place?.label,
      value: switch (a.kind) {
        AskKind.note => said == null ? 'None' : '',
        AskKind.choice => given == null ? '–' : label(given),
        AskKind.number => '${report.crowd ?? '–'}',
        AskKind.time => _clock(a),
      },
      tone: given?.tone,
      note: [
        if (said != null) (said, false),
        if (a == Ask.vehicle && given == Answer.present) ..._vehicleStory,
      ],
    );
  }

  /// "Ambulance with crew, GR 1234-24. Arrived 2:38 pm, after the warm-up
  /// began. Left 3:40 pm, back 4:20 pm: took a player to hospital"
  List<(String, bool)> get _vehicleStory {
    final plate = report.plate.trim();
    return [
      (
        [
          ?answer(Ask.vehicleType)?.label,
          if (plate.isNotEmpty) plate,
        ].join(', '),
        false,
      ),
      ('. Arrived ${_clock(Ask.vehicleArrived)}', false),
      if (isVehicleLate) ...[(', ', false), ('after the warm-up began', true)],
      ('.', false),
      if (report.left) ...[
        (' Left ${_clock(Ask.vehicleLeft)}, ', false),
        if (report.notBack)
          ("didn't come back", true)
        else
          ('back ${_clock(Ask.vehicleBack)}', false),
        if (note(Ask.vehicleWhy) case final why?) (': $why', false),
      ],
    ];
  }

  String _clock(Ask ask) => time(ask) == null ? '–' : formatTime(time(ask)!);

  // ---------- The sections ----------

  int left(ReportSection s) => asks(s).where((a) => !isAnswered(a)).length;
  bool isDone(ReportSection s) => left(s) == 0;

  bool isStarted(ReportSection s) => asks(s).any(
    (a) =>
        answer(a) != null ||
        note(a) != null ||
        report.times[a] != null ||
        (a == Ask.crowd && report.crowd != null),
  );

  int problems(ReportSection s) =>
      asks(s).where((a) => answer(a)?.isBad ?? false).length;

  int get sectionsDone => ReportSection.counted.where(isDone).length;
  int get totalLeft => ReportSection.counted.fold(0, (sum, s) => sum + left(s));
  bool get isComplete => totalLeft == 0;

  /// The section "6 still to answer" opens.
  ReportSection? get firstUnfinished =>
      ReportSection.counted.where((s) => !isDone(s)).firstOrNull;

  /// The line under a section's name. [ReportSection.players] says what
  /// Check players found instead (`CommissionerFacts.checkLine`).
  String line(ReportSection s) {
    if (s == ReportSection.notes) {
      return note(Ask.extra) ?? 'Only if there is something';
    }
    final missing = left(s);
    if (missing == 0) {
      final bad = problems(s);
      return bad == 0
          ? 'Done'
          : 'Done · $bad ${bad == 1 ? 'problem' : 'problems'}';
    }
    if (isStarted(s)) return '$missing still to answer';
    final all = asks(s).where((a) => !isOptional(a)).length;
    return '$all ${all == 1 ? 'question' : 'questions'}';
  }
}
