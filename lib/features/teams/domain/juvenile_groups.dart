import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';

/// A juvenile club's age groups (HT3): one, two or all three of U13, U15
/// and U17, saved as `juvenileCategories` on the registration and the team.
abstract final class JuvenileGroups {
  /// Reads `juvenileCategories`, youngest first. Null when it isn't there
  /// (a club from before HT3, or a Division club).
  static List<AgeGroup>? fromList(Object? raw) {
    if (raw is! List) return null;
    final groups = inOrder([
      for (final item in raw)
        if (item is String) ?AgeGroup.fromString(item),
    ]);
    return groups.isEmpty ? null : groups;
  }

  /// What a club plays in: nothing without the Juvenile, and all three for
  /// a juvenile club from before HT3 (nothing disappears).
  static List<AgeGroup> of(
    Set<Competition> competitions,
    Iterable<AgeGroup>? chosen,
  ) => !competitions.contains(Competition.juvenile)
      ? const []
      : inOrder(chosen ?? AgeGroup.values);

  /// Youngest first, each once.
  static List<AgeGroup> inOrder(Iterable<AgeGroup> groups) => [
    for (final g in AgeGroup.values)
      if (groups.contains(g)) g,
  ];

  /// What Firestore stores: `['U13', 'U17']`.
  static List<String> toList(Iterable<AgeGroup> groups) => [
    for (final g in inOrder(groups)) g.label,
  ];

  /// "U13", "U13 and U17", "U13, U15 and U17"
  static String text(Iterable<AgeGroup> groups) {
    final labels = toList(groups);
    if (labels.length < 2) return labels.join();
    return '${labels.sublist(0, labels.length - 1).join(', ')} '
        'and ${labels.last}';
  }

  /// The same groups, whatever their order
  static bool same(Iterable<AgeGroup> a, Iterable<AgeGroup> b) =>
      a.toSet().containsAll(b) && b.toSet().containsAll(a);

  /// The groups whose season is published, seen in the matches themselves:
  /// "Make the season" names them `<season>_juvenile-league_U15_md3_…`.
  /// Matches the FA adds by hand don't publish a season.
  static Set<AgeGroup> publishedIn(Iterable<Fixture> matches) => {
    for (final f in matches)
      if (f.ageGroup case final g?)
        if (f.id.startsWith(
          '${Fixture.leagueId(f.season, f.category)}_${g.label}_md',
        ))
          g,
  };
}

/// What a club already has in one age group: its players (still waiting
/// ones too; not a child the FA found not eligible) and its matches (not
/// cancelled ones). With either, the group can't be taken out.
class AgeGroupUse {
  const AgeGroupUse({this.players = 0, this.matches = 0});

  final int players;
  final int matches;

  bool get isEmpty => players == 0 && matches == 0;

  static Map<AgeGroup, AgeGroupUse> of(
    String teamId, {
    required Iterable<Player> players,
    required Iterable<Fixture> matches,
  }) => {
    for (final g in AgeGroup.values)
      g: AgeGroupUse(
        players: players
            .where(
              (p) => p.teamId == teamId && p.ageGroup == g && !p.notEligible,
            )
            .length,
        matches: matches
            .where(
              (f) => f.ageGroup == g && !f.isCancelled && f.hasTeam(teamId),
            )
            .length,
      ),
  };
}

/// Why an age group can't be put in or taken out, or null when it can.
/// Each group by itself (Isaac, 26 Dec 2026): U13 is fixed once the U13
/// season is published, while U15 can still change.
String? whyGroupIsFixed(
  AgeGroup group, {
  required bool entered,
  required Set<AgeGroup> published,
  AgeGroupUse use = const AgeGroupUse(),
}) {
  final name = group.label;
  if (published.contains(group)) {
    return entered
        ? "The $name season is published, so $name can't be taken out."
        : "The $name season is published, so $name can't be added.";
  }
  if (!entered || use.isEmpty) return null;
  final has = [
    if (use.players > 0)
      '${use.players} ${use.players == 1 ? 'player' : 'players'}',
    if (use.matches > 0)
      '${use.matches} ${use.matches == 1 ? 'match' : 'matches'}',
  ].join(' and ');
  return "$name has $has, so it can't be taken out.";
}
