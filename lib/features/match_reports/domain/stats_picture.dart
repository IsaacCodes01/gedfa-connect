import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';

/// The label's colour on a box of the picture.
enum BoxTone { blue, yellow, red }

typedef StatBox = ({String label, int count, BoxTone tone});

StatBox _box(String label, int count, [BoxTone tone = BoxTone.blue]) =>
    (label: label, count: count, tone: tone);

/// What one of the two pictures to share says (HT8): the words and the
/// numbers, no drawing. Made from [SeasonStats], so a picture always agrees
/// with the page.
class StatsPicture {
  const StatsPicture({
    required this.titleLines,
    required this.competition,
    required this.side,
    required this.sideSmall,
    required this.rows,
    required this.fileName,
    this.missing = 0,
  });

  /// "Matchday / facts"
  final List<String> titleLines;

  /// "Division · League"
  final String competition;

  /// Up the left side: "Matchday 6", and small at the top "Season 2026/27".
  final String side;
  final String sideSmall;
  final List<List<StatBox>> rows;
  final String fileName;

  /// Matches of this matchday that aren't in the numbers yet.
  final int missing;

  /// Two rows: bigger boxes.
  bool get few => rows.length < 3;

  /// The matches a matchday picture is about: matchdays belong to the
  /// league, so "All" means the league here.
  static (SeasonStats, StatComp) matchdayPart(
    SeasonStats stats,
    StatComp comp,
  ) => comp == StatComp.all
      ? (stats.only((f) => !f.isCupMatch), StatComp.league)
      : (stats, comp);

  /// [stats] of the page, for one [round].
  factory StatsPicture.matchday(
    SeasonStats stats, {
    required int round,
    required StatSide side,
    required StatComp comp,
    required String season,
  }) {
    final (part, kind) = matchdayPart(stats, comp);
    final s = part.only((f) => f.round == round);
    return StatsPicture(
      titleLines: const ['Matchday', 'facts'],
      competition: '${side.fullLabel} · ${kind.label}',
      side: 'Matchday $round',
      sideSmall: 'Season $season',
      rows: [_results(s), _goals(s)],
      fileName: _file(['matchday $round', side.label, kind.label, season]),
      missing: s.stillToPlay + s.waitingForReport,
    );
  }

  factory StatsPicture.general(
    SeasonStats stats, {
    required StatSide side,
    required StatComp comp,
    required String season,
  }) {
    final s = stats;
    final scored = s.total(StatCategory.penalties);
    return StatsPicture(
      titleLines: const ['General', 'stats'],
      competition:
          '${side.fullLabel} · '
          '${comp == StatComp.all ? 'All competitions' : comp.label}',
      side: 'Season $season',
      sideSmall: _until(s, comp),
      rows: [
        _results(s),
        [..._goals(s), _box('Clean sheets', s.total(StatCategory.cleanSheets))],
        [
          _box('1st half goals', s.goalsInHalf(1)),
          _box('2nd half goals', s.goalsInHalf(2)),
          _box('Yellow cards', s.yellows, BoxTone.yellow),
          _box('Red cards', s.straightReds + s.secondYellows, BoxTone.red),
        ],
        [
          _box('Penalties awarded', scored + s.missedPenalties),
          _box('Penalties scored', scored),
          _box('Penalties missed', s.missedPenalties),
          _box('Own goals', s.total(StatCategory.ownGoals)),
        ],
      ],
      fileName: _file([
        'general stats',
        side.label,
        comp == StatComp.all ? '' : comp.label,
        season,
      ]),
    );
  }

  static List<StatBox> _results(SeasonStats s) => [
    _box('Matches', s.settled),
    _box('Home wins', s.homeWins),
    _box('Away wins', s.awayWins),
    _box('Draws', s.draws),
  ];

  static List<StatBox> _goals(SeasonStats s) => [
    _box('Goals', s.goals),
    _box('Home goals', s.homeGoals),
    _box('Away goals', s.awayGoals),
  ];

  /// "After matchday 7" only when it is true: a league, and nothing up to
  /// that matchday is missing. Otherwise "So far".
  static String _until(SeasonStats s, StatComp comp) {
    final List<MatchdayChoice> days = s.matchdays;
    if (comp != StatComp.league || days.isEmpty) return 'So far';
    final last = days.first.round;
    final part = s.only((f) => f.round <= last);
    return part.stillToPlay + part.waitingForReport == 0
        ? 'After matchday $last'
        : 'So far';
  }

  /// "gedfa-matchday-6-division-league-2026-27.png"
  static String _file(List<String> parts) =>
      '${['gedfa', for (final p in parts)
        if (p.isNotEmpty) p].join('-').toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-')}.png';
}
