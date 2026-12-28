import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/played_match.dart';
import 'package:gedfa_connect/features/match_reports/data/report_duties.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_facts.dart';
import 'package:gedfa_connect/features/match_reports/domain/commissioner_report.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/player_checks/data/player_check_repository.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';

/// The draft (null = nothing written yet), and whether the last save on
/// this device failed.
typedef CommissionerDraft = ({CommissionerReport? report, bool saveFailed});

/// The commissioner's draft (4d3), saved **on the device** at every answer,
/// so it needs no internet: like the referee's (`ReportDraftNotifier`), one
/// per person and match.
class CommissionerDraftNotifier extends Notifier<CommissionerDraft> {
  CommissionerDraftNotifier(this.fixtureId);

  final String fixtureId;

  static String keyFor(String uid, String fixtureId) =>
      'commissionerDraft_${uid}_$fixtureId';

  String? _key;

  @override
  CommissionerDraft build() {
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    final key = _key = uid == null ? null : keyFor(uid, fixtureId);
    final text = key == null
        ? null
        : ref.watch(sharedPreferencesProvider).getString(key);
    try {
      return (
        report: text == null
            ? null
            : CommissionerReport.fromMap(jsonDecode(text)),
        saveFailed: false,
      );
    } on FormatException {
      return (report: null, saveFailed: false);
    }
  }

  Future<void> save(CommissionerReport report) async {
    final key = _key;
    final saved = report.saved(DateTime.now());
    state = (report: saved, saveFailed: key == null);
    if (key == null) return;
    var ok = false;
    try {
      ok = await ref
          .read(sharedPreferencesProvider)
          .setString(key, jsonEncode(saved.toMap()));
    } catch (_) {
      // The browser may refuse (private window, no space): say so below
    }
    if (!ok && ref.mounted) state = (report: state.report, saveFailed: true);
  }
}

final commissionerDraftProvider =
    NotifierProvider.family<
      CommissionerDraftNotifier,
      CommissionerDraft,
      String
    >(CommissionerDraftNotifier.new);

/// What the app fills in for one match. The sheets and Check players are
/// asked for only once they are open: before that the rules refuse them.
final commissionerFactsProvider = Provider.autoDispose
    .family<CommissionerFacts?, String>((ref, fixtureId) {
      final f = ref.watch(fixtureProvider(fixtureId)).value;
      if (f == null) return null;
      final locked = f.lockedViewsOpen(ref.watch(minuteProvider));
      final played = ref.watch(playedMatchProvider(fixtureId));
      final sheets = {
        if (locked)
          for (final id in [f.home.id, f.away.id])
            id: ref.watch(teamSheetProvider((fixtureId, id))),
      };
      final checks = locked ? ref.watch(playerChecksProvider(fixtureId)) : null;
      return CommissionerFacts(
        fixture: f,
        officials: ref.watch(matchOfficialsProvider(fixtureId)).value,
        isLocked: locked,
        sheets: {
          for (final MapEntry(key: id, value: read) in sheets.entries)
            if (read.hasValue) id: read.value,
        },
        checks: checks?.value,
        failed: [
          ...sheets.values,
          ?checks,
        ].any((read) => read.hasError && !read.hasValue),
        // 4d4 opens it to the commissioner as soon as the referee sends it
        refereeReport: (played?.isFinal ?? false) ? played!.report : null,
      );
    });

/// What the home club said about its ground, for "Club says". Null: say
/// nothing (another ground, or it couldn't be read).
final groundSaidProvider = Provider.autoDispose
    .family<({HomeGround? ground})?, String>((ref, fixtureId) {
      final f = ref.watch(fixtureProvider(fixtureId)).value;
      final season = ref.watch(seasonFixturesProvider).value;
      if (f == null || season == null || !isUsualGround(f, season)) return null;
      final read = ref.watch(homeGroundProvider(f.home.id));
      return read.hasValue ? (ground: read.value) : null;
    });
