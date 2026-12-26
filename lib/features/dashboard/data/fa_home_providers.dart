import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/features/dashboard/domain/fa_home.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/data/match_report_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/season_leaders.dart';
import 'package:gedfa_connect/features/match_reports/domain/sent_report.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';

/// The saved sheets of up to 30 matches; the key is their IDs, with spaces.
final _savedSheetsProvider = StreamProvider.autoDispose
    .family<Set<SheetKey>, String>(
      (ref, ids) => ref.watch(teamSheetRepositoryProvider).watchSaved([
        ...ids.split(' '),
      ]),
    );

extension WaitingReportIds on List<WaitingReport> {
  Set<String> get ids => {for (final r in this) r.fixtureId};
}

/// What the FA's Home knows about the matches: today's and yesterday's by
/// where they stand, and the next matchdays.
class FaMatches {
  const FaMatches({
    this.today = const [],
    this.yesterday = const [],
    this.next = const [],
    this.sheetsUnread = false,
  });

  final List<DayMatch> today;

  /// Only on a day without matches, and only until every report of
  /// yesterday is approved.
  final List<DayMatch> yesterday;
  final List<NextDay> next;

  /// The team sheets couldn't be read: nothing is said about them.
  final bool sheetsUnread;

  bool get isMatchDay => today.isNotEmpty;
  List<DayMatch> get shown => isMatchDay ? today : yesterday;

  /// Reports the list on top already shows: Needs you leaves them out.
  Set<String> get shownIds => {for (final m in shown) m.fixture.id};
}

final faMatchesProvider = Provider.autoDispose<AsyncValue<FaMatches>>((ref) {
  final fixtures = ref.watch(seasonFixturesProvider);
  final officials = ref.watch(seasonOfficialsProvider);
  for (final a in <AsyncValue<Object?>>[fixtures, officials]) {
    if (a.hasError) return AsyncError(a.error!, a.stackTrace!);
  }
  if (!fixtures.hasValue || !officials.hasValue) return const AsyncLoading();
  final all = fixtures.value!, people = officials.value!;
  final now = ref.watch(minuteProvider);
  final next = nextMatchdayMatches(all, now);

  final ids = {
    for (final m in dayMatches(all, people, null, null, now)) m.fixture.id,
    for (final f in next) f.id,
  }.toList()..sort();
  Set<SheetKey>? sheets = {};
  var unread = false;
  for (var i = 0; i < ids.length; i += 30) {
    final part = ref.watch(
      _savedSheetsProvider(ids.skip(i).take(30).join(' ')),
    );
    if (part.hasError) {
      unread = true;
    } else if (!part.hasValue) {
      return const AsyncLoading();
    } else {
      sheets.addAll(part.value!);
    }
  }
  if (unread) sheets = null;

  final toReview = ref.watch(reportsToReviewProvider).value?.ids;
  final today = dayMatches(all, people, sheets, toReview, now);
  final yesterday = today.isEmpty
      ? dayMatches(all, people, sheets, toReview, now, daysAgo: 1)
      : const <DayMatch>[];
  return AsyncData(
    FaMatches(
      today: today,
      yesterday: yesterday.every((m) => m.stage == DayStage.done)
          ? const []
          : yesterday,
      next: nextDays(next, people, sheets),
      sheetsUnread: unread,
    ),
  );
});

/// The tile "Match reports approved": the Division league, like the mockup.
class ReportCounts {
  const ReportCounts({
    this.approved = 0,
    this.played = 0,
    this.toReview = 0,
    this.late_ = 0,
  });

  final int approved;
  final int played;
  final int toReview;
  final int late_;
}

final reportCountsProvider = Provider<ReportCounts>((ref) {
  final now = ref.watch(minuteProvider);
  final matches = [
    for (final f
        in ref.watch(seasonFixturesProvider).value ?? const <Fixture>[])
      if (f.category == Competition.division &&
          !f.isCupMatch &&
          (f.result != null || f.isPlayed(now)))
        f,
  ];
  final ids = {for (final f in matches) f.id};
  return ReportCounts(
    approved: matches.where((f) => f.result?.isApproved ?? false).length,
    played: matches.length,
    toReview: (ref.watch(reportsToReviewProvider).value ?? const [])
        .where((r) => ids.contains(r.fixtureId))
        .length,
    late_: ref
        .watch(lateReportsProvider)
        .where((d) => ids.contains(d.fixture.id))
        .length,
  );
});

/// Season stats on Home: the Division, from the approved reports.
final seasonLeadersProvider = Provider<AsyncValue<SeasonLeaders>>((ref) {
  final fixtures = ref.watch(seasonFixturesProvider);
  return ref
      .watch(approvedReportsProvider)
      .whenData(
        (reports) => SeasonLeaders.of(
          [
            for (final f in fixtures.value ?? const <Fixture>[])
              if (f.category == Competition.division) f,
          ],
          [for (final r in reports) r.report],
        ),
      );
});

/// Whom the FA calls about a club: the team manager, else the first
/// official with a phone number (they are on the club's registration).
Official? contactOf(List<Official> officials) {
  final reachable = [
    for (final o in officials)
      if (o.phone.trim().isNotEmpty) o,
  ];
  return reachable
          .where((o) => o.role == OfficialRole.teamManager)
          .firstOrNull ??
      reachable.firstOrNull;
}

final clubContactProvider = Provider.family<Official?, String>((ref, teamId) {
  final uid = (ref.watch(allTeamsProvider).value ?? const [])
      .where((t) => t.id == teamId)
      .firstOrNull
      ?.requestUid;
  final request = (ref.watch(allTeamRequestsProvider).value ?? const [])
      .where((r) => r.uid == uid)
      .firstOrNull;
  return request == null ? null : contactOf(request.officials);
});
