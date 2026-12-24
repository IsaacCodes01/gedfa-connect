import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// The log as its writer sees it, and how safe it is.
class LiveLogState {
  const LiveLogState({
    this.log = const LiveLog(),
    this.pending = const {},
    this.refused = false,
    this.saveFailed = false,
    this.squads = const {},
  });

  final LiveLog log;

  /// Entries GEDFA hasn't confirmed yet.
  final Set<String> pending;

  /// GEDFA said no (someone else is the 4th official now, the match was
  /// postponed…). The entries stay on this phone.
  final bool refused;

  /// This device couldn't keep its own copy.
  final bool saveFailed;

  /// Both teams' names, kept for when there is no signal.
  final Map<String, ReportSquad> squads;

  bool get isSynced => pending.isEmpty;
}

/// Writes the live log (4a2): first in the phone's own drawer, then to
/// GEDFA. An entry leaves the "on its way" list only when GEDFA has it, so
/// a flat battery, a closed page or an hour with no signal loses nothing:
/// the next time the app opens it is sent again.
class LiveLogWriter extends Notifier<LiveLogState> {
  LiveLogWriter(this.fixtureId);

  final String fixtureId;

  static String keyFor(String uid, String fixtureId) =>
      '${prefixFor(uid)}$fixtureId';
  static String prefixFor(String uid) => 'liveLog_${uid}_';

  String? _uid;
  LiveLog? _server;
  LiveLog _mine = const LiveLog();
  Map<String, ReportSquad> _squads = const {};
  bool _refused = false;
  bool _saveFailed = false;

  /// Entry → its change number, so an answer about an older version of an
  /// entry never marks the newer one as sent.
  final _pending = <String, int>{};
  var _change = 0;

  @override
  LiveLogState build() {
    final uid = _uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    _server = null;
    _mine = const LiveLog();
    _squads = const {};
    _refused = _saveFailed = false;
    _pending.clear();
    if (uid == null) return const LiveLogState();

    _read(
      ref.watch(sharedPreferencesProvider).getString(keyFor(uid, fixtureId)),
    );
    var ready = false;
    ref.listen(liveLogProvider(fixtureId), (_, next) {
      if (!next.hasValue || next.hasError) return;
      _server = next.value;
      if (ready) _show();
    }, fireImmediately: true);
    ready = true;
    if (_pending.isNotEmpty) scheduleMicrotask(retry);
    return _now();
  }

  void _read(String? text) {
    if (text == null) return;
    try {
      final m = jsonDecode(text) as Map;
      _mine = LiveLog.fromMap(m['log'] as Map);
      _squads = {
        for (final e in (m['squads'] as Map? ?? const {}).entries)
          '${e.key}': ReportSquad.fromMap(e.value),
      };
      for (final key in m['pending'] as List? ?? const []) {
        _pending['$key'] = ++_change;
      }
    } catch (_) {
      // Not readable: GEDFA's copy is used
    }
  }

  LiveLogState _now() => LiveLogState(
    log: LiveLog.merge(_server, _mine, {..._pending.keys}),
    pending: {..._pending.keys},
    refused: _refused,
    saveFailed: _saveFailed,
    squads: _squads,
  );

  void _show() {
    if (ref.mounted) state = _now();
  }

  Future<void> _keep() async {
    final uid = _uid;
    if (uid == null) return;
    var ok = false;
    try {
      ok = await ref
          .read(sharedPreferencesProvider)
          .setString(
            keyFor(uid, fixtureId),
            jsonEncode({
              'log': _mine.toMap(),
              'squads': {
                for (final e in _squads.entries) e.key: e.value.toMap(),
              },
              'pending': [..._pending.keys],
            }),
          );
    } catch (_) {
      // The browser may refuse (private window, no space)
    }
    if (_saveFailed == ok) {
      _saveFailed = !ok;
      _show();
    }
  }

  // ---------- What the logger does ----------

  /// Who is writing, and the names on both sheets.
  void open(
    AppointedOfficial me,
    OfficialPlace place,
    Map<String, ReportSquad> squads,
  ) {
    _mine = _mine.copyWith(byName: me.name, place: place);
    _squads = squads;
  }

  /// Adds [e], or corrects the entry with its ID. A new one gets the time
  /// as its ID, so two phones never use the same.
  int put(MatchEvent e) {
    final known = state.log.events.containsKey(e.id);
    final now = DateTime.now().millisecondsSinceEpoch;
    var id = known || e.id > now ? e.id : now;
    while (!known && state.log.events.containsKey(id)) {
      id++;
    }
    _changed('$id', {...state.log.events, id: e.withId(id)});
    return id;
  }

  void remove(int id) => _changed('$id', {...state.log.events}..remove(id));

  void setPeriod({
    LiveStage? stage,
    Map<int, int>? addedTime,
    DateTime? secondHalfAt,
  }) => _write(
    LiveLog.periodKey,
    state.log.copyWith(
      stage: stage,
      addedTime: addedTime,
      secondHalfAt: secondHalfAt,
    ),
  );

  void _changed(String key, Map<int, MatchEvent> events) =>
      _write(key, state.log.copyWith(events: events));

  void _write(String key, LiveLog next) {
    if (_uid == null) return;
    _mine = next.copyWith(byName: _mine.byName, place: _mine.place);
    _pending[key] = ++_change;
    _show();
    unawaited(_keep());
    unawaited(_send(key));
  }

  /// Sends everything that isn't confirmed again.
  void retry() {
    if (!ref.mounted) return;
    _refused = false;
    _show();
    for (final key in [..._pending.keys]) {
      unawaited(_send(key));
    }
  }

  Future<void> _send(String key) async {
    final uid = _uid, change = _pending[key];
    if (uid == null || change == null) return;
    try {
      await ref
          .read(liveLogRepositoryProvider)
          .save(fixtureId, log: _mine, key: key, by: uid);
      if (!ref.mounted || _pending[key] != change) return;
      _pending.remove(key);
      if (_pending.isEmpty) _refused = false;
      _show();
      await _keep();
    } catch (_) {
      if (!ref.mounted || _pending[key] != change) return;
      _refused = true;
      _show();
    }
  }
}

final liveLogWriterProvider =
    NotifierProvider.family<LiveLogWriter, LiveLogState, String>(
      LiveLogWriter.new,
    );

/// When the app opens: entries still waiting on this phone are sent, from
/// whatever screen the official is on.
final liveLogResumeProvider = Provider<void>((ref) {
  final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
  if (uid == null) return;
  final prefs = ref.watch(sharedPreferencesProvider);
  final prefix = LiveLogWriter.prefixFor(uid);
  for (final key in prefs.getKeys().where((k) => k.startsWith(prefix))) {
    try {
      final saved = jsonDecode(prefs.getString(key) ?? '{}') as Map;
      if ((saved['pending'] as List? ?? const []).isEmpty) continue;
    } catch (_) {
      continue;
    }
    ref.listen(
      liveLogWriterProvider(key.substring(prefix.length)),
      (_, _) {},
      fireImmediately: true,
    );
  }
});
