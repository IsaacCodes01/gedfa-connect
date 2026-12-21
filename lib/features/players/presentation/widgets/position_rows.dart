import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/players/domain/player.dart';
import 'package:gedfa_connect/features/players/domain/player_profile.dart';
import 'package:gedfa_connect/features/players/domain/position.dart';
import 'package:gedfa_connect/features/settings/data/data_saver_provider.dart';

/// Players in rows by position, 3 photo cards per row on a phone.
/// Used by the team's Squad and Positions tabs and by the FA's team screen,
/// so a change to the cards shows everywhere.
///
/// How to use:
/// ```dart
/// PositionRows(
///   sections: sectionsByGroup(players),
///   cardLine: CardLine.squad,
///   onTap: (player) => ...,
/// )
/// ```

// ── What each card's small second line says ─────────────────────────────

enum CardLine {
  /// Team Squad tab: "GE26-0007 · RCB", "AMF · awaiting FA",
  /// "LW · needs correcting".
  squad,

  /// FA: "GE26-0007 · RCB" when approved, "AMF · 22 yrs" otherwise
  /// (the FA checks the age against the photo).
  fa,

  /// Positions tab: "RCB · 24 yrs".
  positionAndAge,
}

/// Extra things a card can show (Player profiles tab, 2.3d).
class CardExtra {
  const CardExtra({this.badge, this.availability, this.line, this.banLeft});

  /// 'C' or 'VC' in a gold circle (top right).
  final String? badge;

  /// For approved players the bottom strip shows this instead of
  /// "Approved": Available (green), Injured (red), Unavailable (grey).
  final Availability? availability;

  /// A third small line, e.g. "1.82 m · Right".
  final String? line;

  /// Suspended by the FA (3.1e1, SP3): matches left. The bottom strip says
  /// "Suspended · 2 left" in red, over anything else.
  final int? banLeft;
}

// ── Sections ─────────────────────────────────────────────────────────────

/// One row: a heading with a coloured bar, then the players' cards.
class PlayerSection {
  const PlayerSection({
    required this.title,
    required this.accent,
    required this.players,
    this.code = '',
  });

  final String title; // e.g. "Defenders" or "Left-back (LB)"
  final Color accent;

  /// In the coloured square before the title (MT-i): "GK", "DEF", "LB".
  final String code;
  final List<Player> players;

  /// Average age in full years, e.g. 22.
  int get averageAge => players.isEmpty
      ? 0
      : (players.map((p) => p.age).reduce((a, b) => a + b) / players.length)
            .round();
}

/// Plural name and accent colour of each position group.
/// MT-i (mockup MT5): solid squares with white letters, the same in dark
/// mode.
(String, Color) groupStyle(PositionGroup group, {required bool isDark}) =>
    switch (group) {
      PositionGroup.gk => ('Goalkeepers', AppColors.tileOrange),
      PositionGroup.def => ('Defenders', AppColors.deepBlue),
      PositionGroup.mid => ('Midfielders', AppColors.greenInk),
      PositionGroup.fwd => ('Forwards', AppColors.error),
    };

/// "GK", "DEF", "MID", "FWD" in a section's square.
String groupCode(PositionGroup group) => switch (group) {
  PositionGroup.gk => 'GK',
  PositionGroup.def => 'DEF',
  PositionGroup.mid => 'MID',
  PositionGroup.fwd => 'FWD',
};

/// Sorts players by position group, then jersey number.
List<Player> sortedBySquadOrder(Iterable<Player> players) =>
    [...players]..sort((a, b) {
      final byGroup = a.positionGroup.index.compareTo(b.positionGroup.index);
      return byGroup != 0 ? byGroup : a.jerseyNo.compareTo(b.jerseyNo);
    });

/// One section per position group that has players:
/// Goalkeepers, Defenders, Midfielders, Forwards.
List<PlayerSection> sectionsByGroup(
  Iterable<Player> players, {
  required bool isDark,
}) {
  final sorted = sortedBySquadOrder(players);
  return [
    for (final group in PositionGroup.values)
      if (sorted.any((p) => p.positionGroup == group))
        PlayerSection(
          title: groupStyle(group, isDark: isDark).$1,
          accent: groupStyle(group, isDark: isDark).$2,
          code: groupCode(group),
          players: [
            for (final p in sorted)
              if (p.positionGroup == group) p,
          ],
        ),
  ];
}

/// One section per detailed position inside [group], in the order of the
/// Position list: "Centre-back (CB)", "Right centre-back (RCB)", ...
List<PlayerSection> sectionsByPosition(
  Iterable<Player> players,
  PositionGroup group, {
  required bool isDark,
}) {
  final accent = groupStyle(group, isDark: isDark).$2;
  final sorted = sortedBySquadOrder(players);
  return [
    for (final position in Position.inGroup(group))
      if (sorted.any((p) => p.position == position))
        PlayerSection(
          title: '${position.label} (${position.code})',
          accent: accent,
          code: position.code,
          players: [
            for (final p in sorted)
              if (p.position == position) p,
          ],
        ),
  ];
}

// ── The rows ─────────────────────────────────────────────────────────────

class PositionRows extends StatelessWidget {
  const PositionRows({
    super.key,
    required this.sections,
    required this.cardLine,
    required this.onTap,
    this.headingTrailing,
    this.extras = const {},
    this.selecting = false,
    this.picked = const {},
    this.query = '',
  });

  final List<PlayerSection> sections;

  /// The search words, marked on the names and IDs (MT-i).
  final String query;
  final CardLine cardLine;
  final ValueChanged<Player> onTap;

  /// Small text on the right of each heading, e.g. "Avg age 22 · 1.79 m".
  final String Function(PlayerSection section)? headingTrailing;

  /// Extra card details by player ID (badges, availability, a third line).
  final Map<String, CardExtra> extras;

  /// FA select mode: pending players get a tick box, the others fade.
  final bool selecting;
  final Set<String> picked; // player IDs

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections)
          _Section(
            section: section,
            cardLine: cardLine,
            onTap: onTap,
            headingTrailing: headingTrailing,
            extras: extras,
            selecting: selecting,
            picked: picked,
            query: query,
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.section,
    required this.cardLine,
    required this.onTap,
    required this.headingTrailing,
    required this.extras,
    required this.selecting,
    required this.picked,
    required this.query,
  });

  final PlayerSection section;
  final String query;
  final CardLine cardLine;
  final ValueChanged<Player> onTap;
  final String Function(PlayerSection section)? headingTrailing;
  final Map<String, CardExtra> extras;
  final bool selecting;
  final Set<String> picked;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final players = section.players;
    const gap = 10.0;

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Heading (MT-i): [DEF] Defenders 4 ——— (+ "Avg age 22")
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 2, bottom: 10),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: section.accent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      section.code,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Semantics(
                    header: true,
                    label: '${section.title}, ${players.length}',
                    excludeSemantics: true,
                    child: Text.rich(
                      TextSpan(
                        text: section.title,
                        children: [
                          TextSpan(
                            text: '  ${players.length}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 1,
                    color: isDark
                        ? AppColors.darkCardBorder
                        : AppColors.cardBorder,
                  ),
                ),
                if (headingTrailing != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    headingTrailing!(section),
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Grid: 3 cards per row on a phone, more on wider screens.
          // Built row by row so all cards in a row have the same height.
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = (constraints.maxWidth / 170).floor().clamp(3, 5);
              return Column(
                children: [
                  for (var i = 0; i < players.length; i += columns)
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var c = 0; c < columns; c++) ...[
                              if (c > 0) const SizedBox(width: gap),
                              Expanded(
                                child: i + c < players.length
                                    ? PlayerGridCard(
                                        player: players[i + c],
                                        cardLine: cardLine,
                                        extra: extras[players[i + c].id],
                                        selecting: selecting,
                                        selected: picked.contains(
                                          players[i + c].id,
                                        ),
                                        query: query,
                                        onTap: () => onTap(players[i + c]),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ── One card ─────────────────────────────────────────────────────────────

/// One player (MT-i, mockup MT5): the photo with the number bubble (and
/// the gold C / VC), a small status strip under it, then the name and a
/// small line (see [CardLine]). Rejected: a soft red border. Selected (FA
/// select mode): a blue border and a tick. Shared by the Squad, Positions,
/// Profiles and the FA's team page.
class PlayerGridCard extends ConsumerWidget {
  const PlayerGridCard({
    super.key,
    required this.player,
    required this.cardLine,
    required this.onTap,
    this.extra,
    this.selecting = false,
    this.selected = false,
    this.query = '',
  });

  final Player player;
  final CardLine cardLine;
  final VoidCallback onTap;
  final CardExtra? extra;
  final bool selecting;
  final bool selected;

  /// Search words to mark on the name and the player ID.
  final String query;

  /// The small second line under the name.
  String get _line {
    final code = player.playerCode;
    final pos = player.position.code;
    final age = '${player.age} yrs';
    final approved = player.status == ApprovalStatus.approved;

    return switch (cardLine) {
      // The strip says the status (MT-i): "GE26-0007 · RCB" or "LB"
      CardLine.squad => code == null ? pos : '$code · $pos',
      CardLine.fa => approved && code != null ? '$code · $pos' : '$pos · $age',
      CardLine.positionAndAge => '$pos · $age',
    };
  }

  /// The strip's words for the registration status. The team reads what
  /// it must do ("Awaiting FA", "Correct it", on Squad and Profiles, MT7);
  /// the FA its own words.
  String _registrationWords() {
    final squad = cardLine != CardLine.fa;
    return switch (player.status) {
      ApprovalStatus.approved => 'Approved',
      ApprovalStatus.pending =>
        player.isJuvenile
            ? 'Screening'
            : squad
            ? 'Awaiting FA'
            : 'Pending',
      // Juvenile (2.14d): final, or sent back to correct
      ApprovalStatus.rejected =>
        player.isJuvenile
            ? (player.notEligible
                  ? 'Not eligible'
                  : squad
                  ? 'Not passed'
                  : 'To correct')
            : squad
            ? 'Correct it'
            : 'Rejected',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final status = player.status;
    final isPending = status == ApprovalStatus.pending;
    final isRejected = status == ApprovalStatus.rejected;
    final faded = selecting && !isPending;

    final green = (
      isDark ? AppColors.darkApprovedBg : AppColors.approvedBg,
      isDark ? AppColors.darkApprovedText : AppColors.approvedText,
    );
    final gold = (
      isDark ? AppColors.darkPendingBg : AppColors.goldBg,
      isDark ? AppColors.darkPendingText : AppColors.goldInk,
    );
    final red = (
      isDark ? AppColors.darkRejectedBg : AppColors.rejectedBg,
      isDark ? AppColors.darkRejectedText : AppColors.rejectedText,
    );
    const solidRed = (AppColors.ghanaRed, Colors.white);

    final banLeft = extra?.banLeft;
    // Approved players on the Player profiles tab show their availability
    final availability = status == ApprovalStatus.approved
        ? extra?.availability
        : null;
    final (statusText, (statusBg, statusInk)) = banLeft != null
        ? ('Suspended · $banLeft left', solidRed)
        : switch (availability) {
            Availability.available => ('Available', green),
            Availability.injured => ('Injured', solidRed),
            Availability.unavailable => (
              'Unavailable',
              (
                isDark ? AppColors.darkTrack : AppColors.track,
                scheme.onSurfaceVariant,
              ),
            ),
            null => (
              _registrationWords(),
              switch (status) {
                ApprovalStatus.approved => green,
                ApprovalStatus.pending => gold,
                ApprovalStatus.rejected => red,
              },
            ),
          };
    final badge = extra?.badge;
    final extraLine = extra?.line;

    final borderColor = selected
        ? scheme.primary
        : isRejected
        ? (isDark ? AppColors.darkDangerLine : AppColors.dangerLine)
        : (isDark ? AppColors.darkCardBorder : AppColors.cardBorder);

    // The full 300×400 photo: the 96×128 thumbnail looks blurry this big.
    // Data saver: a silhouette instead of downloading photos.
    final photo = ref.watch(dataSaverProvider) ? null : player.photoUrl;
    final tones = AppColors.photoTones;
    final silhouette = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tones[player.jerseyNo % tones.length], AppColors.heroDark],
        ),
      ),
      child: const Align(
        alignment: Alignment.bottomCenter,
        child: Icon(Icons.person_rounded, size: 70, color: Colors.white70),
      ),
    );
    final small = TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant);

    return Semantics(
      button: true,
      selected: selecting ? selected : null,
      label:
          '${player.fullName}, number ${player.jerseyNo}, '
          '${player.position.label}, $statusText',
      excludeSemantics: true,
      child: Opacity(
        opacity: faded ? 0.45 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: isDark ? null : cardShadow,
          ),
          child: Material(
            color: scheme.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: borderColor, width: selected ? 2 : 1),
            ),
            child: InkWell(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Photo with the number bubble and the armband
                  AspectRatio(
                    aspectRatio: 1.15,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        photo == null || photo.isEmpty
                            ? silhouette
                            : Image.network(
                                photo,
                                fit: BoxFit.cover,
                                // The face, not the shirt
                                alignment: const Alignment(0, -0.5),
                                // Sharper shrinking than the default
                                filterQuality: FilterQuality.high,
                                errorBuilder: (_, _, _) => silhouette,
                              ),
                        Positioned(
                          left: 6,
                          top: 6,
                          child: _NumberChip(number: player.jerseyNo),
                        ),
                        if (selecting && isPending)
                          Positioned(
                            right: 6,
                            top: 6,
                            child: _TickBox(selected: selected),
                          ),
                        if (badge != null && !selecting)
                          Positioned(
                            right: 6,
                            top: 6,
                            child: _ArmbandBadge(text: badge),
                          ),
                      ],
                    ),
                  ),
                  // The status strip: "APPROVED", "SUSPENDED · 2 LEFT"
                  Container(
                    color: statusBg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 3,
                    ),
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        statusText.toUpperCase(),
                        maxLines: 1,
                        style: TextStyle(
                          color: statusInk,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(7, 6, 7, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HighlightText(
                          player.fullName,
                          query: query,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 1),
                        HighlightText(_line, query: query, style: small),
                        if (extraLine != null)
                          Text(
                            extraLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: small.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The soft shadow under a photo card (light mode only).
const cardShadow = [
  BoxShadow(
    color: AppColors.softShadow,
    blurRadius: 18,
    offset: Offset(0, 6),
    spreadRadius: -10,
  ),
];

class _NumberChip extends StatelessWidget {
  const _NumberChip({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.numberBubble,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$number',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Gold "C" or "VC" circle: captain / vice-captain.
class _ArmbandBadge extends StatelessWidget {
  const _ArmbandBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.ghanaGold,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.heroDark,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Round tick box in the corner of a card in select mode.
class _TickBox extends StatelessWidget {
  const _TickBox({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? scheme.primary : Colors.white.withValues(alpha: 0.9),
        border: Border.all(
          color: selected ? scheme.primary : AppColors.darkMuted,
          width: 2,
        ),
      ),
      child: selected
          ? Icon(Icons.check_rounded, size: 16, color: scheme.onPrimary)
          : null,
    );
  }
}
