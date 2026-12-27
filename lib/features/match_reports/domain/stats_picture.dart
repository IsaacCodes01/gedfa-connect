import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture_lists.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_stats.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';

/// The label's colour on a box of the picture.
enum BoxTone { blue, yellow, red }

/// [words] instead of the number: "2 of 3".
typedef StatBox = ({String label, int count, BoxTone tone, String? words});

StatBox _box(
  String label,
  int count, [
  BoxTone tone = BoxTone.blue,
  String? words,
]) => (label: label, count: count, tone: tone, words: words);

/// The two sizes for Instagram, Facebook, X and the website.
enum PictureSize {
  post('Post', 1080, 1350, rows: 9, space: 890, gap: 11),
  story('Story', 1080, 1920, rows: 11, space: 1034, gap: 8);

  const PictureSize(
    this.label,
    this.width,
    this.height, {
    required this.rows,
    required this.space,
    required this.gap,
  });

  final String label;
  final double width;
  final double height;

  /// Lines of a list on one picture. The first picture has one less: the
  /// big first place, or "and 2 more with 4", needs the room.
  final int rows;

  /// How high the middle of a light picture is, and the space between its
  /// lines. A story keeps its top and foot free for the phone's buttons.
  final double space;
  final double gap;
}

/// The pictures of the "Picture" list.
/// The last three are a club's own (My team); [ourList] is one stat of its
/// players.
enum PictureKind {
  players,
  teams,
  facts,
  general,
  fixtures,
  ourSeason,
  ourPlayers,
  ourList,
}

/// The middle of a picture; the header and the foot are always the same.
/// A new picture (the league table) is one more of these, and one more
/// drawing in `stats_picture_view.dart`.
sealed class PictureContent {
  const PictureContent();
}

/// Boxes with a number (navy).
class BoxesContent extends PictureContent {
  const BoxesContent(this.rows);

  final List<List<StatBox>> rows;

  /// Up to three rows: bigger letters.
  bool get few => rows.length < 4;
}

/// A ranking, or a part of it.
class ListContent extends PictureContent {
  const ListContent({
    required this.category,
    required this.rows,
    this.leader = false,
    this.solo = false,
    this.own,
    this.rest,
  });

  final StatCategory category;
  final List<StatRow> rows;

  /// The first line is alone in first place: it gets the big place.
  final bool leader;

  /// The only name of a club's own list: a big card (Isaac, 27 Dec 2026).
  final bool solo;

  /// A club's own list: its crest and name stand once, under the title.
  final FixtureSide? own;

  /// "and 2 more with 4", when the list goes on.
  final String? rest;
}

/// The coming matches, by day.
class FixturesContent extends PictureContent {
  const FixturesContent(this.days);

  final List<(String, List<Fixture>)> days;

  static const headingHeight = 41.0;
  static const matchHeight = 144.0;
}

/// A club's own picture: its name and record on the gold banner, then its
/// numbers in boxes, or its players.
class TeamContent extends PictureContent {
  const TeamContent(
    this.team, {
    this.boxes = const [],
    this.players = const [],
  });

  final TeamSeason team;
  final List<List<StatBox>> boxes;
  final List<TeamPlayer> players;

  static int rowsOn(PictureSize size) => size == PictureSize.post ? 7 : 8;
}

/// The photo a picture to share may show: never of a child. So nothing for
/// U13, U15 and U17, and nothing for a juvenile who plays in the Division
/// (Isaac, 27 Dec 2026). When it isn't sure who it is: no photo.
String? photoForPicture(Player? player, StatSide side) =>
    player == null || player.isJuvenile || side != StatSide.division
    ? null
    : player.photoUrl ?? player.thumbUrl;

/// What a picture to share says (HT8, Season Stats 2 C): the words and the
/// numbers, no drawing. Made from [SeasonStats], so a picture always agrees
/// with the page.
class StatsPicture {
  const StatsPicture({
    required this.titleLines,
    required this.category,
    required this.competition,
    required this.side,
    required this.sideSmall,
    required this.content,
    required this.fileName,
    this.size = PictureSize.post,
    this.missing = 0,
    this.page = 1,
    this.pages = 1,
  });

  /// "Matchday / facts"
  final List<String> titleLines;

  /// The badge under the title, on every picture: "Division 3",
  /// "Juvenile U15"
  final String category;

  /// Beside it: "League", "All competitions"
  final String competition;

  /// Up the left side: "Matchday 6", and small at the top "Season 2026/27".
  final String side;
  final String sideSmall;
  final PictureContent content;
  final String fileName;
  final PictureSize size;

  /// Matches of this matchday that aren't in the numbers yet.
  final int missing;

  /// "2 of 4"
  final int page;
  final int pages;

  /// Navy for the boxes, light for everything else (Isaac's choice).
  bool get light => content is! BoxesContent;

  /// Which pictures there is something to say on: the first one is what the
  /// page shows.
  static List<PictureKind> kindsFor(
    SeasonStats stats, {
    required StatCategory category,
    required StatComp comp,
    bool teams = false,
  }) {
    final part = matchdayPart(stats, comp).$1;
    return [
      if (category != StatCategory.overview)
        for (final t in [teams, !teams])
          if (_counted(stats, category, t).isNotEmpty)
            t ? PictureKind.teams : PictureKind.players,
      if (!stats.isEmpty) PictureKind.general,
      if (part.matchdays.isNotEmpty) PictureKind.facts,
      if (part.comingMatchdays.isNotEmpty) PictureKind.fixtures,
    ];
  }

  /// Only a missed penalty isn't a place in "Penalties scored".
  /// [own]: only the players of this team.
  static List<StatRow> _counted(
    SeasonStats s,
    StatCategory c,
    bool teams, [
    String? own,
  ]) => [
    for (final r
        in own == null ? s.ranking(c, teams: teams) : s.rankingInside(own, c))
      if (r.count > 0) r,
  ];

  /// The lists a club can share of its own players, and how many names each
  /// has: only the ones with at least one.
  static List<(StatCategory, int)> ownLists(SeasonStats stats, String teamId) =>
      [
        for (final c in const [
          StatCategory.goals,
          StatCategory.assists,
          StatCategory.cleanSheets,
          StatCategory.cards,
          StatCategory.yellow,
          StatCategory.red,
          StatCategory.penalties,
          StatCategory.headers,
          StatCategory.freeKicks,
          StatCategory.ownGoals,
        ])
          if (_counted(stats, c, false, teamId).length case final n when n > 0)
            (c, n),
      ];

  static List<String> _ownTitle(StatCategory c) => switch (c) {
    StatCategory.overview => const ['Our', 'season'],
    StatCategory.goals => const ['Our top', 'scorers'],
    StatCategory.assists => const ['Our', 'assists'],
    StatCategory.cards => const ['Our', 'cards'],
    StatCategory.yellow => const ['Our yellow', 'cards'],
    StatCategory.red => const ['Our red', 'cards'],
    StatCategory.cleanSheets => const ['Our clean', 'sheets'],
    StatCategory.penalties => const ['Our', 'penalties'],
    StatCategory.ownGoals => const ['Our own', 'goals'],
    StatCategory.headers => const ['Our', 'headers'],
    StatCategory.freeKicks => const ['Our', 'free kicks'],
  };

  /// A big card is for good news only.
  static bool _isGood(StatCategory c) => !const {
    StatCategory.cards,
    StatCategory.yellow,
    StatCategory.red,
    StatCategory.ownGoals,
  }.contains(c);

  static List<String> _titleOf(StatCategory c, bool teams) => switch (c) {
    StatCategory.overview => const ['General', 'stats'],
    StatCategory.goals => teams ? ['Team', 'goals'] : ['Top', 'scorers'],
    StatCategory.assists => [teams ? 'Team' : 'Most', 'assists'],
    StatCategory.cards => [teams ? 'Team' : 'Most', 'cards'],
    StatCategory.yellow => const ['Yellow', 'cards'],
    StatCategory.red => const ['Red', 'cards'],
    StatCategory.cleanSheets => const ['Clean', 'sheets'],
    StatCategory.penalties => const ['Penalties', 'scored'],
    StatCategory.ownGoals => const ['Own', 'goals'],
    StatCategory.headers => const ['Headed', 'goals'],
    StatCategory.freeKicks => const ['Free-kick', 'goals'],
  };

  /// How many names, and how many pictures all of them need.
  static ({int all, int first, int pages}) listLength(
    SeasonStats stats, {
    required StatCategory category,
    required bool teams,
    required PictureSize size,
    String? own,
  }) {
    final all = _counted(stats, category, teams, own).length;
    final each = _linesOn(size, own);
    final first = each - 1;
    return (
      all: all,
      first: all < first ? all : first,
      pages: all <= first ? 1 : 1 + ((all - first) / each).ceil(),
    );
  }

  /// The club's name under the title takes the room of one line.
  static int _linesOn(PictureSize size, String? own) =>
      size.rows - (own == null ? 0 : 1);

  /// The ranking of the page: the first names on one picture, or with [all]
  /// everybody on numbered pictures. The words never get smaller. [own] is a
  /// team: only its own players, from My team.
  static List<StatsPicture> list(
    SeasonStats stats, {
    required StatCategory category,
    required bool teams,
    required StatSide side,
    required StatComp comp,
    required String season,
    PictureSize size = PictureSize.post,
    bool all = false,
    String? own,
  }) {
    final rows = _counted(stats, category, teams, own);
    final each = _linesOn(size, own);
    final n = listLength(
      stats,
      category: category,
      teams: teams,
      size: size,
      own: own,
    );
    final pages = all ? n.pages : 1;
    final alone = rows.length == 1 || rows.length > 1 && rows[1].place > 1;
    return [
      for (var page = 1; page <= pages; page++)
        () {
          final from = page == 1 ? 0 : n.first + (page - 2) * each;
          final here = rows
              .skip(from)
              .take(page == 1 ? n.first : each)
              .toList();
          return StatsPicture(
            titleLines: own == null
                ? _titleOf(category, teams)
                : _ownTitle(category),
            category: side.publicLabel,
            competition: comp.fullLabel,
            side: 'Season $season',
            sideSmall: own == null ? _until(stats, comp) : 'So far',
            content: ListContent(
              category: category,
              rows: here,
              leader: page == 1 && alone,
              solo: own != null && rows.length == 1 && _isGood(category),
              own: own == null ? null : rows.first.team,
              rest: all ? null : _rest(rows, here.length, category),
            ),
            size: size,
            page: page,
            pages: pages,
            fileName: _file([
              if (own != null) rows.first.team.name,
              category.label,
              if (own == null) teams ? 'teams' : 'players',
              side.label,
              comp == StatComp.all ? '' : comp.label,
              season,
              _sizeName(size),
              if (pages > 1) '$page of $pages',
            ]),
          );
        }(),
    ];
  }

  /// Nobody level with the last name is forgotten in silence.
  static String? _rest(List<StatRow> rows, int shown, StatCategory c) {
    if (rows.length <= shown) return null;
    final last = rows[shown - 1].count;
    final level = rows.skip(shown).where((r) => r.count == last).length;
    return level > 0
        ? 'and $level more with $last'
              '${c == StatCategory.cards ? ' ${last == 1 ? 'card' : 'cards'}' : ''}'
        : '${rows.length - shown} more in GEDFA Connect';
  }

  /// A club's own numbers.
  static StatsPicture ourSeason(
    TeamSeason team, {
    required StatSide side,
    required StatComp comp,
    required String season,
    PictureSize size = PictureSize.post,
  }) => _ofTeam(
    'season',
    TeamContent(
      team,
      boxes: [
        [
          _box('Goals', team.total(StatCategory.goals)),
          _box('Conceded', team.conceded),
          _box('Assists', team.total(StatCategory.assists)),
          _box('Clean sheets', team.total(StatCategory.cleanSheets)),
        ],
        [
          _box('Yellow cards', team.total(StatCategory.yellow), BoxTone.yellow),
          _box('Red cards', team.total(StatCategory.red), BoxTone.red),
          _box(
            'Penalties',
            team.total(StatCategory.penalties),
            BoxTone.blue,
            team.penalties,
          ),
          _box('Own goals', team.total(StatCategory.ownGoals)),
        ],
      ],
    ),
    side: side,
    comp: comp,
    season: season,
    size: size,
  );

  /// Its players with a number, the most of [by] first; all of them, on
  /// numbered pictures.
  static List<StatsPicture> ourPlayers(
    TeamSeason team, {
    required StatSide side,
    required StatComp comp,
    required String season,
    StatCategory by = StatCategory.goals,
    PictureSize size = PictureSize.post,
  }) {
    final all = team.players(by);
    final rows = TeamContent.rowsOn(size);
    final pages = (all.length / rows).ceil();
    return [
      for (var page = 1; page <= pages; page++)
        _ofTeam(
          'players',
          TeamContent(
            team,
            players: all.skip((page - 1) * rows).take(rows).toList(),
          ),
          side: side,
          comp: comp,
          season: season,
          size: size,
          page: page,
          pages: pages,
        ),
    ];
  }

  static StatsPicture _ofTeam(
    String what,
    TeamContent content, {
    required StatSide side,
    required StatComp comp,
    required String season,
    required PictureSize size,
    int page = 1,
    int pages = 1,
  }) => StatsPicture(
    titleLines: ['Our', what],
    category: side.publicLabel,
    competition: comp.fullLabel,
    side: 'Season $season',
    sideSmall: 'So far',
    content: content,
    size: size,
    page: page,
    pages: pages,
    fileName: _file([
      content.team.side.name,
      what,
      side.label,
      comp == StatComp.all ? '' : comp.label,
      season,
      _sizeName(size),
      if (pages > 1) '$page of $pages',
    ]),
  );

  /// The coming matches of one [round]; more than fit go on the next
  /// picture, under their own day.
  static List<StatsPicture> fixtures(
    SeasonStats stats, {
    required int round,
    required StatSide side,
    required StatComp comp,
    required String season,
    PictureSize size = PictureSize.post,
  }) {
    final (part, kind) = matchdayPart(stats, comp);
    final pages = <List<(String, List<Fixture>)>>[];
    var left = 0.0;
    for (final f in part.coming.where((f) => f.round == round)) {
      final day = switch (f.kickoffAt) {
        final at? => formatLongDate(at),
        null => 'Date to come',
      };
      final match = FixturesContent.matchHeight + size.gap;
      final heading = FixturesContent.headingHeight + size.gap;
      final newDay = pages.isEmpty || pages.last.last.$1 != day;
      final need = match + (newDay ? heading : 0);
      if (pages.isEmpty || need > left) {
        pages.add([
          (day, [f]),
        ]);
        // The last one has no space under it
        left = size.space + size.gap - heading - match;
        continue;
      }
      newDay ? pages.last.add((day, [f])) : pages.last.last.$2.add(f);
      left -= need;
    }
    return [
      for (final (i, days) in pages.indexed)
        StatsPicture(
          titleLines: const ['Matchday', 'fixtures'],
          category: side.publicLabel,
          competition: kind.label,
          side: 'Matchday $round',
          sideSmall: 'Season $season',
          content: FixturesContent(days),
          size: size,
          page: i + 1,
          pages: pages.length,
          fileName: _file([
            'fixtures matchday $round',
            side.label,
            kind.label,
            season,
            _sizeName(size),
            if (pages.length > 1) '${i + 1} of ${pages.length}',
          ]),
        ),
    ];
  }

  static String _sizeName(PictureSize size) =>
      size == PictureSize.post ? '' : size.name;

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
    PictureSize size = PictureSize.post,
  }) {
    final (part, kind) = matchdayPart(stats, comp);
    final s = part.only((f) => f.round == round);
    return StatsPicture(
      titleLines: const ['Matchday', 'facts'],
      category: side.publicLabel,
      competition: kind.label,
      side: 'Matchday $round',
      sideSmall: 'Season $season',
      size: size,
      content: BoxesContent([_results(s), _goals(s), _cards(s)]),
      fileName: _file([
        'matchday $round',
        side.label,
        kind.label,
        season,
        _sizeName(size),
      ]),
      missing: s.stillToPlay + s.waitingForReport,
    );
  }

  factory StatsPicture.general(
    SeasonStats stats, {
    required StatSide side,
    required StatComp comp,
    required String season,
    PictureSize size = PictureSize.post,
  }) {
    final s = stats;
    final scored = s.total(StatCategory.penalties);
    return StatsPicture(
      titleLines: const ['General', 'stats'],
      category: side.publicLabel,
      competition: comp.fullLabel,
      side: 'Season $season',
      sideSmall: _until(s, comp),
      size: size,
      content: BoxesContent([
        _results(s),
        [..._goals(s), _box('Clean sheets', s.total(StatCategory.cleanSheets))],
        [
          _box('1st half goals', s.goalsInHalf(1)),
          _box('2nd half goals', s.goalsInHalf(2)),
          ..._cards(s),
        ],
        [
          _box('Penalties awarded', scored + s.missedPenalties),
          _box('Penalties scored', scored),
          _box('Penalties missed', s.missedPenalties),
          _box('Own goals', s.total(StatCategory.ownGoals)),
        ],
      ]),
      fileName: _file([
        'general stats',
        side.label,
        comp == StatComp.all ? '' : comp.label,
        season,
        _sizeName(size),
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

  static List<StatBox> _cards(SeasonStats s) => [
    _box('Yellow cards', s.yellows, BoxTone.yellow),
    _box('Red cards', s.straightReds + s.secondYellows, BoxTone.red),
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
