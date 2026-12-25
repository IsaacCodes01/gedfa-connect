import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';

/// The minutes of one match (4a1): how long a half is, and which minutes
/// may have added time ("45+2"). Division and U17 play 2 × 45 minutes, U15
/// 2 × 40, U13 2 × 25; a cup match may go on to two halves of 15 more.
class MatchClock {
  const MatchClock({this.half = 45, this.extraTime = false});

  factory MatchClock.of(Fixture f, {bool extraTime = false}) => MatchClock(
    extraTime: extraTime,
    half: switch (f.ageGroup) {
      AgeGroup.u15 => 40,
      AgeGroup.u13 => 25,
      AgeGroup.u17 || null => 45,
    },
  );

  final int half;
  final bool extraTime;

  /// Added time in one half is never more than this.
  static const maxAdded = 20;

  /// The last minute of each half: 45, 90 (and 105, 120).
  List<int> get edges => [
    half,
    half * 2,
    if (extraTime) ...[half * 2 + 15, half * 2 + 30],
  ];

  int get last => edges.last;

  bool isEdge(int minute) => edges.contains(minute);

  /// 0 = first half, 1 = second half, 2 and 3 = extra time.
  int periodOf(int minute) {
    final i = edges.indexWhere((e) => minute <= e);
    return i < 0 ? edges.length - 1 : i;
  }

  /// What the timeline says at the end of each half.
  String periodEnd(int period) => switch (period) {
    0 => 'Half-time',
    1 => extraTime ? '${half * 2} minutes' : 'Full time',
    2 => 'Half-time in extra time',
    _ => '$last minutes',
  };

  String periodName(int period) => switch (period) {
    0 => 'First half',
    1 => 'Second half',
    2 => 'Extra time, first half',
    _ => 'Extra time, second half',
  };

  /// Why this minute can't be right, or null.
  String? problem(int? minute, int? added) {
    if (minute == null || minute < 1 || minute > last) {
      return 'The minute goes from 1 to $last';
    }
    if (added == null || added < 0 || added > maxAdded) {
      return 'Added time goes from 1 to $maxAdded';
    }
    if (added > 0 && !isEdge(minute)) {
      return 'Added time only follows ${edges.join(' or ')}';
    }
    return null;
  }

  /// "28", "45+2" or "45 + 2" as typed: (minute, added), or null.
  static (int, int)? parse(String text) {
    final m = RegExp(
      r"^(\d{1,3})(?:\+(\d{1,2}))?$",
    ).firstMatch(text.replaceAll(RegExp(r"[\s'’]"), ''));
    if (m == null) return null;
    return (int.parse(m[1]!), int.parse(m[2] ?? '0'));
  }

  /// "23'" or "45+2'"
  static String text(int minute, int added) =>
      "$minute${added > 0 ? '+$added' : ''}'";
}
