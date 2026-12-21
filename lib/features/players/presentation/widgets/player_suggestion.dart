import 'package:flutter/widgets.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/presentation/widgets/player_photo.dart';

/// A player on the floating search card (MT-k): the photo, the name, and
/// "GE26-0007 · #10 · RCB" (plus [team] when the FA searches every club).
SearchSuggestion playerSuggestion(
  Player p, {
  required VoidCallback onTap,
  String? team,
  String? group,
}) => SearchSuggestion(
  title: p.fullName,
  subtitle: [
    ?p.playerCode,
    '#${p.jerseyNo}',
    p.position.code,
    ?team,
  ].join(' · '),
  leading: PlayerAvatar(name: p.fullName, url: p.thumbUrl, size: 36),
  group: group,
  onTap: onTap,
);
