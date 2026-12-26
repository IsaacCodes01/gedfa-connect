import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/constants/firestore_paths.dart';
import 'package:gedfa_connect/core/constants/season.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/notifications/data/notification_writer.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/juvenile_groups.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';

const _timeout = Duration(seconds: 15);

/// A club's juvenile age groups (HT3), and which groups' seasons are
/// already published (`settings/publishedGroups`).
class AgeGroupsRepository {
  AgeGroupsRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _published =>
      _db.doc(FirestorePaths.publishedGroups);

  static Set<AgeGroup> _readPublished(Map<String, dynamic>? data) => {
    ...?JuvenileGroups.fromList(data?[Season.current]),
  };

  /// The groups whose season is published this season, live.
  Stream<Set<AgeGroup>> watchPublished() =>
      _published.snapshots().map((doc) => _readPublished(doc.data()));

  /// "The U15 season is published": written just BEFORE its first matches,
  /// so nobody can change who plays in it while they are being saved.
  Future<void> markPublished(Set<AgeGroup> groups) => _published
      .set({
        Season.current: FieldValue.arrayUnion(JuvenileGroups.toList(groups)),
      }, SetOptions(merge: true))
      .timeout(_timeout);

  /// Stops a change that isn't allowed, with the reason in plain words:
  /// a published season, or a group taken out that still has players or
  /// matches. Read fresh from the server; the rules check it again (they
  /// can't count the players still waiting, or the matches).
  Future<void> check({
    required String teamId,
    required List<AgeGroup> from,
    required List<AgeGroup> to,
  }) async {
    final changed = [
      for (final g in AgeGroup.values)
        if (from.contains(g) != to.contains(g)) g,
    ];
    if (changed.isEmpty) return;
    final (published, players, matches) = await (
      _published.get(),
      _db
          .collection(FirestorePaths.players)
          .where('teamId', isEqualTo: teamId)
          .get(),
      _db
          .collection(FirestorePaths.fixtures)
          .where('teamIds', arrayContains: teamId)
          .get(),
    ).wait.timeout(_timeout);
    final fixtures = [
      for (final doc in matches.docs)
        if (Fixture.fromMap(doc.id, doc.data()) case final f?
            when f.season == Season.current)
          f,
    ];
    final use = AgeGroupUse.of(
      teamId,
      players: [
        for (final doc in players.docs) Player.fromMap(doc.id, doc.data()),
      ],
      matches: fixtures,
    );
    final closed = {
      ..._readPublished(published.data()),
      ...JuvenileGroups.publishedIn(fixtures),
    };
    for (final g in changed) {
      final why = whyGroupIsFixed(
        g,
        entered: from.contains(g),
        published: closed,
        use: use[g]!,
      );
      if (why != null) throw AgeGroupFixedException(why);
    }
  }

  /// The FA changes a club's age groups itself, and the club's bell says so.
  Future<void> change(Team team, List<AgeGroup> to) async {
    await check(teamId: team.id, from: team.ageGroups, to: to);
    final batch = _db.batch()
      ..update(_db.doc(FirestorePaths.team(team.id)), {
        'juvenileCategories': JuvenileGroups.toList(to),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    NotificationWriter(_db).forTeamInBatch(
      batch,
      kind: NotificationKind.ageGroupsChanged,
      teamId: team.id,
      teamName: team.name,
      name: JuvenileGroups.text(to),
    );
    await batch.commit().timeout(_timeout);
  }

  /// League settings › Repair (needed once, safe to run again): writes all
  /// three age groups on every juvenile club from before HT3, and marks the
  /// seasons that were already published. Returns how many it wrote.
  Future<int> repair() async {
    var fixed = 0;
    final matches = await _db
        .collection(FirestorePaths.fixtures)
        .where('season', isEqualTo: Season.current)
        .get()
        .timeout(_timeout);
    final published = JuvenileGroups.publishedIn([
      for (final doc in matches.docs) ?Fixture.fromMap(doc.id, doc.data()),
    ]);
    final known = _readPublished(
      (await _published.get().timeout(_timeout)).data(),
    );
    final missing = published.difference(known);
    if (missing.isNotEmpty) {
      await markPublished(missing);
      fixed += missing.length;
    }

    final teams = await _db
        .collection(FirestorePaths.teams)
        .get()
        .timeout(_timeout);
    for (final doc in teams.docs) {
      final data = doc.data();
      final plays = Competition.fromList(data['categories'] as List<dynamic>?);
      if (!plays.contains(Competition.juvenile) ||
          data['juvenileCategories'] != null) {
        continue;
      }
      await doc.reference
          .update({
            'juvenileCategories': JuvenileGroups.toList(AgeGroup.values),
            'updatedAt': FieldValue.serverTimestamp(),
          })
          .timeout(_timeout);
      fixed++;
    }
    return fixed;
  }
}

final ageGroupsRepositoryProvider = Provider<AgeGroupsRepository>((ref) {
  return AgeGroupsRepository(sessionFirestore(ref));
});

/// The age groups whose season is published (teams and the FA).
final publishedGroupsProvider = StreamProvider<Set<AgeGroup>>((ref) {
  return ref.watch(ageGroupsRepositoryProvider).watchPublished();
});
