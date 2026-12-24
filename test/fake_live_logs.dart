import 'dart:async';

import 'package:gedfa_connect/features/match_reports/data/live_log_repository.dart';
import 'package:gedfa_connect/features/match_reports/domain/live_log.dart';

/// GEDFA's side of the live log, for tests: it takes one entry at a time
/// like the real one, can lose its signal, and can say no.
class FakeLiveLogs implements LiveLogRepository {
  FakeLiveLogs([this.server]);

  LiveLog? server;
  bool refuse = false;
  final saves = <String>[];
  final _changes = StreamController<LiveLog?>.broadcast();
  Completer<void>? _noSignal;

  void loseSignal() => _noSignal = Completer();
  void signalBack() {
    _noSignal?.complete();
    _noSignal = null;
  }

  /// Someone else's phone wrote.
  void arrive(LiveLog log) => _changes.add(server = log);

  @override
  Stream<LiveLog?> watch(String fixtureId) async* {
    yield server;
    yield* _changes.stream;
  }

  @override
  Future<void> save(
    String fixtureId, {
    required LiveLog log,
    required String key,
    required String by,
  }) async {
    await _noSignal?.future;
    if (refuse) throw StateError('permission-denied');
    saves.add(key);
    arrive(LiveLog.merge(server ?? const LiveLog(), log, {key}));
  }
}
