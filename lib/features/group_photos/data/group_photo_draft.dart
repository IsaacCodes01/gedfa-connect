import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';

/// A photo that waits on this phone until the FA has it (4d7).
class GroupPhotoDraft {
  const GroupPhotoDraft({
    required this.id,
    required this.photo,
    required this.playerIds,
    required this.takenAt,
    this.fromGallery = false,
    this.url,
  });

  /// The moment it was added, in milliseconds: its name at GEDFA too, so a
  /// photo is never sent twice.
  final String id;
  final Uint8List photo;
  final List<String> playerIds;
  final DateTime takenAt;
  final bool fromGallery;

  /// Uploaded already; only the message to GEDFA is left.
  final String? url;

  GroupPhotoDraft copyWith({List<String>? playerIds, String? url}) =>
      GroupPhotoDraft(
        id: id,
        photo: photo,
        playerIds: playerIds ?? this.playerIds,
        takenAt: takenAt,
        fromGallery: fromGallery,
        url: url ?? this.url,
      );

  String toText() => jsonEncode({
    'photo': base64Encode(photo),
    'playerIds': playerIds,
    'takenAt': takenAt.toIso8601String(),
    'gallery': fromGallery,
    'url': ?url,
  });

  static GroupPhotoDraft? fromText(String id, String? text) {
    if (text == null) return null;
    try {
      final m = jsonDecode(text) as Map;
      return GroupPhotoDraft(
        id: id,
        photo: base64Decode(m['photo'] as String),
        playerIds: (m['playerIds'] as List).cast<String>(),
        takenAt: DateTime.parse(m['takenAt'] as String),
        fromGallery: m['gallery'] == true,
        url: m['url'] as String?,
      );
    } catch (_) {
      return null; // not ours to read any more
    }
  }
}

/// The photos of one request ([GroupPhotoAsk.id]) that wait on this phone,
/// the oldest first.
class GroupPhotoDrafts extends Notifier<List<GroupPhotoDraft>> {
  GroupPhotoDrafts(this.askId);

  final String askId;

  static String prefixFor(String uid) => 'groupPhoto_${uid}_';

  String? _prefix;

  @override
  List<GroupPhotoDraft> build() {
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    if (uid == null) {
      _prefix = null;
      return const [];
    }
    final prefix = _prefix = '${prefixFor(uid)}${askId}_';
    final prefs = ref.watch(sharedPreferencesProvider);
    return [
      for (final key in prefs.getKeys())
        if (key.startsWith(prefix))
          ?GroupPhotoDraft.fromText(
            key.substring(prefix.length),
            prefs.getString(key),
          ),
    ]..sort((a, b) => a.id.compareTo(b.id));
  }

  /// Adds it, or keeps what changed. False: this phone couldn't keep it
  /// (it is full); it is still sent while the app is open.
  Future<bool> save(GroupPhotoDraft draft) async {
    final prefix = _prefix;
    if (prefix == null) return false;
    state = [
      for (final d in state)
        if (d.id != draft.id) d,
      draft,
    ]..sort((a, b) => a.id.compareTo(b.id));
    try {
      return await ref
          .read(sharedPreferencesProvider)
          .setString('$prefix${draft.id}', draft.toText());
    } catch (_) {
      return false;
    }
  }

  Future<void> remove(String id) async {
    final prefix = _prefix;
    if (prefix == null) return;
    state = [
      for (final d in state)
        if (d.id != id) d,
    ];
    await ref.read(sharedPreferencesProvider).remove('$prefix$id');
  }
}

final groupPhotoDraftsProvider =
    NotifierProvider.family<GroupPhotoDrafts, List<GroupPhotoDraft>, String>(
      GroupPhotoDrafts.new,
    );
