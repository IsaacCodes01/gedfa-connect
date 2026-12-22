import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/player_checks/data/player_check_repository.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';

/// MD-fix (Isaac, 22 Dec 2026): logging out and in as another person (the
/// chairman, then a referee, in one browser) must never reuse a listener
/// of the person before: the rules may have refused it for them.
void main() {
  late StreamController<User?> auth;
  late _FakeDb db;
  late ProviderContainer container;

  setUp(() {
    auth = StreamController<User?>.broadcast();
    db = _FakeDb();
    container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => auth.stream),
        firestoreProvider.overrideWithValue(db),
      ],
    );
    // The app's router always listens to who is signed in
    container.listen(authStateProvider, (_, _) {});
  });

  tearDown(() {
    container.dispose();
    auth.close();
  });

  Future<void> signIn(String? uid) async {
    auth.add(uid == null ? null : _FakeUser(uid));
    await Future<void>.delayed(Duration.zero);
  }

  int opened(String path) => db.opened.where((p) => p.endsWith(path)).length;

  test('signing out and in as another person listens to the sheets and '
      'the players check afresh', () async {
    await signIn('chair');
    container.listen(teamSheetProvider(('f1', 'royal')), (_, _) {});
    container.listen(playerChecksProvider('f1'), (_, _) {});
    await Future<void>.delayed(Duration.zero);
    expect(opened('teamSheets/f1_royal'), 1);
    expect(opened('playerChecks/f1'), 1);

    await signIn(null); // Log out
    await signIn('ref2'); // Log in as the referee
    container.read(teamSheetProvider(('f1', 'royal')));
    container.read(playerChecksProvider('f1'));
    await Future<void>.delayed(Duration.zero);
    // A new listener for the referee, not the chairman's old one
    expect(opened('teamSheets/f1_royal'), greaterThanOrEqualTo(2));
    expect(opened('playerChecks/f1'), greaterThanOrEqualTo(2));
  });

  test('a match closed by the chairman and opened by the referee after '
      'logging in is fetched afresh', () async {
    await signIn('chair');
    final sheet = container.listen(
      teamSheetProvider(('f1', 'royal')),
      (_, _) {},
    );
    await Future<void>.delayed(Duration.zero);
    sheet.close(); // the chairman leaves Match details
    await signIn(null);
    await signIn('ref2');
    container.listen(teamSheetProvider(('f1', 'royal')), (_, _) {});
    await Future<void>.delayed(Duration.zero);
    expect(opened('teamSheets/f1_royal'), 2);
  });

  test('every repository is made again for the next person', () async {
    await signIn('chair');
    final before = [
      container.read(teamSheetRepositoryProvider),
      container.read(playerCheckRepositoryProvider),
      container.read(officialsRepositoryProvider),
      container.read(fixtureRepositoryProvider),
    ];
    await signIn('ref2');
    final after = [
      container.read(teamSheetRepositoryProvider),
      container.read(playerCheckRepositoryProvider),
      container.read(officialsRepositoryProvider),
      container.read(fixtureRepositoryProvider),
    ];
    for (var i = 0; i < before.length; i++) {
      expect(identical(before[i], after[i]), isFalse);
    }
  });

  test('the same person again (a token refresh) keeps the listeners', () async {
    await signIn('ref2');
    final repo = container.read(teamSheetRepositoryProvider);
    await signIn('ref2');
    expect(
      identical(container.read(teamSheetRepositoryProvider), repo),
      isTrue,
    );
  });
}

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Remembers each document a listener opens; the documents never send
/// anything.
class _FakeDb implements FirebaseFirestore {
  final opened = <String>[];

  @override
  DocumentReference<Map<String, dynamic>> doc(String documentPath) {
    opened.add(documentPath);
    return _FakeDoc();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// A stand-in for one document in this test only (the package seals the
// real class; nothing here reaches Firestore).
// ignore: subtype_of_sealed_class
class _FakeDoc implements DocumentReference<Map<String, dynamic>> {
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
