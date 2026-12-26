import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/core/constants/user_role.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/played_match.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// The marks this person may see on the sheets of one match (4c2): P for
/// the starters from the moment the sheet is saved, the rest from kick-off.
/// Null for a postponed or cancelled match, and one nobody kicked off.
///
/// It asks only for what the rules allow: a club's phone never asks for
/// the live log, nor for the report before the FA approved it.
final playedMatchProvider = Provider.autoDispose.family<PlayedMatch?, String>((
  ref,
  fixtureId,
) {
  final f = ref.watch(fixtureProvider(fixtureId)).value;
  if (f == null || !f.isScheduled) return null;
  final kickoff = f.kickoffAt;
  final result = f.result;
  if (PlayedMatch.neverStarted(result)) return null;
  // Before kick-off there is nothing to ask for: only P
  if (result == null &&
      (kickoff == null || ref.watch(minuteProvider).isBefore(kickoff))) {
    return const PlayedMatch();
  }

  final me = ref.watch(appUserProvider).value;
  if (me == null) return const PlayedMatch();
  final isClub = me.role == UserRole.teamAdmin;
  final officials = isClub
      ? null
      : ref.watch(matchOfficialsProvider(fixtureId)).value;
  bool isIn(OfficialPlace place) => officials?[place]?.uid == me.uid;

  if (result != null && result.isApproved) {
    final mayRead =
        isClub || me.role == UserRole.faAdmin || OfficialPlace.values.any(isIn);
    if (!mayRead) return const PlayedMatch();
    final read = ref.watch(sentReportProvider(fixtureId));
    final sent = read.value;
    if (sent == null || !sent.isApproved) {
      return PlayedMatch(unreadable: read.hasError);
    }
    return PlayedMatch(
      report: sent.report,
      isFinal: true,
      approvedAt: sent.approvedAt,
      result: result,
    );
  }

  // The bench's live log: only the three who may read it
  final hasLog = const [
    OfficialPlace.referee,
    OfficialPlace.fourth,
    OfficialPlace.commissioner,
  ].any(isIn);
  final log = hasLog ? ref.watch(liveLogProvider(fixtureId)).value : null;
  return PlayedMatch(report: log?.toReport(f, const {}));
});
