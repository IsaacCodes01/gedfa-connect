import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/core/firebase/reconnect.dart';

/// S11b (Isaac, 23 Dec 2026): Try again on the start-up card really
/// reconnects, at once, and never gets stuck.
void main() {
  test('turns the network off, then on again', () async {
    final db = _FakeDb();
    await reconnectFirestore(db);
    expect(db.calls, ['off', 'on']);
  });

  test('a failing "off" still turns it on', () async {
    final db = _FakeDb(offFails: true);
    await reconnectFirestore(db);
    expect(db.calls, ['off', 'on']);
  });

  // testWidgets runs on a pretend clock, so the 3 s pass at once
  testWidgets('an "off" that never answers still turns it on (after 3 s)', (
    tester,
  ) async {
    final db = _FakeDb(offHangs: true);
    var done = false;
    unawaited(reconnectFirestore(db).then((_) => done = true));
    await tester.pump(const Duration(seconds: 2));
    expect(db.calls, ['off']);
    await tester.pump(const Duration(seconds: 2));
    expect(db.calls, ['off', 'on']);
    expect(done, isTrue);
  });

  test('tries again by itself only when the internet comes back', () {
    expect(cameBackOnline(false, true), isTrue);
    expect(cameBackOnline(true, true), isFalse);
    expect(cameBackOnline(true, false), isFalse);
    expect(cameBackOnline(null, true), isFalse); // the first answer
  });
}

class _FakeDb implements FirebaseFirestore {
  _FakeDb({this.offFails = false, this.offHangs = false});

  final bool offFails;
  final bool offHangs;
  final calls = <String>[];

  @override
  Future<void> disableNetwork() {
    calls.add('off');
    if (offHangs) return Completer<void>().future;
    if (offFails) return Future.error(StateError('offline'));
    return Future.value();
  }

  @override
  Future<void> enableNetwork() {
    calls.add('on');
    return Future.value();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
