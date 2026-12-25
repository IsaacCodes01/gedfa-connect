import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';

/// The photo of the signed team sheet (4b3), kept on this device until
/// GEDFA has it: it may be taken where there is no signal. Null = none.
class SheetPhotoDraft extends Notifier<Uint8List?> {
  SheetPhotoDraft(this.fixtureId);

  final String fixtureId;

  static String keyFor(String uid, String fixtureId) =>
      'matchSheetPhoto_${uid}_$fixtureId';

  String? _key;

  @override
  Uint8List? build() {
    final uid = ref.watch(appUserProvider.select((a) => a.value?.uid));
    if (uid == null) {
      _key = null;
      return null;
    }
    final text = ref
        .watch(sharedPreferencesProvider)
        .getString(_key = keyFor(uid, fixtureId));
    try {
      return text == null ? null : base64Decode(text);
    } on FormatException {
      return null;
    }
  }

  /// False: this device couldn't keep it (it is full).
  Future<bool> save(Uint8List photo) async {
    final key = _key;
    if (key == null) return false;
    state = photo;
    try {
      return await ref
          .read(sharedPreferencesProvider)
          .setString(key, base64Encode(photo));
    } catch (_) {
      return false;
    }
  }

  Future<void> clear() async {
    final key = _key;
    if (state == null || key == null) return;
    state = null;
    await ref.read(sharedPreferencesProvider).remove(key);
  }
}

final sheetPhotoDraftProvider =
    NotifierProvider.family<SheetPhotoDraft, Uint8List?, String>(
      SheetPhotoDraft.new,
    );
