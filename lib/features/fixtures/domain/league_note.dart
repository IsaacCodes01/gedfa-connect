import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';

/// MT-h (mockup MT4c): when the FA postpones or cancels a league match,
/// every OTHER team of that league is told too ("A league match was
/// postponed"). The two teams of the match keep their own note.
///
/// Like a notice pinned in every dressing room of the league, not only
/// in the two that play.
abstract final class LeagueNote {
  /// Only league matches (a cup's teams come with the draw, 3.0c2).
  static bool appliesTo(Fixture f) => f.competitionId.endsWith('-league');

  /// The other teams of [f]'s league, found in the league's matches
  /// ([league]): team ID → its side (the name it plays under there).
  static Map<String, FixtureSide> othersOf(Fixture f, List<Fixture> league) {
    final playing = {f.home.id, f.away.id};
    return {
      for (final m in league)
        if (m.competitionId == f.competitionId)
          for (final side in [m.home, m.away])
            if (!playing.contains(side.id)) side.id: side,
    };
  }

  /// "Matchday 4: Apam Youth v Royal Unique FC is postponed, new date to
  /// come. Reason: Waterlogged pitch." A juvenile match starts "U15 · ".
  static String line(
    Fixture f, {
    required bool cancelled,
    required String reason,
    DateTime? newKickoff,
  }) {
    final group = f.ageGroup == null ? '' : '${f.ageGroup!.label} · ';
    final what = cancelled
        ? 'is cancelled'
        : newKickoff == null
        ? 'is postponed, new date to come'
        : 'is postponed, now ${formatShortDate(newKickoff)}, '
              '${formatTime(newKickoff)}';
    final why = reason.trim().replaceAll(RegExp(r'[.!\s]+$'), '');
    return '${group}Matchday ${f.round}: ${f.home.name} v ${f.away.name} '
        '$what.${why.isEmpty ? '' : ' Reason: $why.'}';
  }
}
