import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';

/// Where a report's draft stands: the draft (null = nothing written yet),
/// and whether the last save on this device failed.
class ReportDraft {
  const ReportDraft({this.report, this.saveFailed = false});

  final MatchReport? report;
  final bool saveFailed;
}

/// The referee's draft (4a1), saved **on the device** at every change
/// (shared preferences), so it needs no internet. One per person and
/// match: two referees sharing a phone never see each other's. Sending it
/// to GEDFA comes in 4b.
class ReportDraftNotifier extends Notifier<ReportDraft> {
  ReportDraftNotifier(this.fixtureId);

  final String fixtureId;

  static String keyFor(String uid, String fixtureId) =>
      'matchReportDraft_${uid}_$fixtureId';

  String? _key;

  @override
  ReportDraft build() {
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    if (uid == null) {
      _key = null;
      return const ReportDraft();
    }
    final key = _key = keyFor(uid, fixtureId);
    final text = ref.watch(sharedPreferencesProvider).getString(key);
    if (text == null) return const ReportDraft();
    try {
      return ReportDraft(report: MatchReport.fromMap(jsonDecode(text)));
    } on FormatException {
      return const ReportDraft();
    }
  }

  /// GEDFA has it: the copy on this device is not needed any more.
  Future<void> clear() async {
    final key = _key;
    state = const ReportDraft();
    if (key != null) await ref.read(sharedPreferencesProvider).remove(key);
  }

  Future<void> save(MatchReport report) async {
    final key = _key;
    final saved = report.copyWith(savedAt: DateTime.now());
    state = ReportDraft(report: saved, saveFailed: key == null);
    if (key == null) return;
    var ok = false;
    try {
      ok = await ref
          .read(sharedPreferencesProvider)
          .setString(key, jsonEncode(saved.toMap()));
    } catch (_) {
      // The browser may refuse (private window, no space): say so below
    }
    if (!ok && ref.mounted) {
      state = ReportDraft(report: state.report, saveFailed: true);
    }
  }
}

final reportDraftProvider =
    NotifierProvider.family<ReportDraftNotifier, ReportDraft, String>(
      ReportDraftNotifier.new,
    );

/// The referee may write from kick-off (at half-time, when there are no
/// other officials), while the match stands.
bool canWriteReport(Fixture f, DateTime now) {
  final kickoff = f.kickoffAt;
  return f.isScheduled && kickoff != null && !now.isBefore(kickoff);
}
