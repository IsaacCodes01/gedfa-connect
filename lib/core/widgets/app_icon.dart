import 'package:flutter/material.dart';

/// Isaac's own pictures used as icons (MT-a, mockup MT1): black on a clear
/// background, so each one is drawn in the colour of its place, like any
/// icon (`ImageIcon`).
///
/// Many widgets take an [IconData] (a tile's icon, a tab's icon). Flutter's
/// [IconData] cannot be extended, so each picture has a stand-in [IconData]
/// here; [AppIcon] sees the stand-in and draws the picture. Widgets that
/// draw an [IconData] they were given use [AppIcon], not [Icon].
abstract final class AppIcons {
  /// The family is only a name: no font is behind it, nothing draws it as
  /// text. It keeps these stand-ins apart from every real icon.
  static const _family = 'GedfaPictures';

  /// A team (football-club.png: shield, ball and rosette). It replaces the
  /// shield everywhere a team is meant.
  static const teamCrest = IconData(0xE001, fontFamily: _family);

  /// The Fixtures tab (calendar.png: a calendar with a ball).
  static const fixtures = IconData(0xE002, fontFamily: _family);

  /// The FA's Players tab (passing.png: a player passing the ball).
  static const players = IconData(0xE003, fontFamily: _family);

  /// The team's Profiles tab (resume.png: a profile sheet and a pencil).
  static const profiles = IconData(0xE004, fontFamily: _family);

  /// The Standings tile (ladder.png, Season Stats 2 E): climbing the table.
  /// Never bars or stairs (Isaac). The tile comes with the table (Phase 5).
  static const standings = IconData(0xE005, fontFamily: _family);

  /// The picture behind [icon], or null for a normal icon.
  static String? pictureOf(IconData icon) => switch (icon) {
    teamCrest => 'assets/images/football-club.png',
    fixtures => 'assets/images/calendar.png',
    players => 'assets/images/passing.png',
    profiles => 'assets/images/resume.png',
    standings => 'assets/images/ladder.png',
    _ => null,
  };
}

/// Draws [icon] like [Icon] does, or Isaac's picture when [icon] is one of
/// [AppIcons]. Size and colour come from the arguments, else from the
/// [IconTheme] around it, as with [Icon].
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  final IconData icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final picture = AppIcons.pictureOf(icon);
    if (picture == null) {
      return Icon(icon, size: size, color: color, semanticLabel: semanticLabel);
    }
    return ImageIcon(
      AssetImage(picture),
      size: size,
      color: color,
      semanticLabel: semanticLabel,
    );
  }
}

/// The team crest picture as a widget, for places that take a widget
/// (a chip's avatar, a segment's icon).
class TeamCrestIcon extends StatelessWidget {
  const TeamCrestIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      AppIcon(AppIcons.teamCrest, size: size, color: color);
}
