import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';
import 'package:gedfa_connect/core/widgets/swipe_cards.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/result_card.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/kit_preview.dart';

// MT-j (mockup MT6): the two cards that swipe at the top of the team's
// Fixtures › Coming up. 1 · the next match (today's deep blue with the
// soft ring; teal on match day), 2 · the team's season.

/// "3 h 20 min", "45 min" until [kickoff].
String timeToKickoff(DateTime kickoff, DateTime now) {
  final d = kickoff.difference(now);
  if (d.inHours >= 1) return '${d.inHours} h ${d.inMinutes % 60} min';
  return '${d.inMinutes.clamp(1, 59)} min';
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The next match: both crests, kick-off, Home / Away, then three glass
/// boxes: the kit for this match, the team sheet and the ground (on match
/// day: the officials). A tap opens the match.
class NextMatchHero extends StatelessWidget {
  const NextMatchHero({
    super.key,
    required this.fixture,
    required this.teamId,
    required this.now,
    this.sheet,
    this.officials,
    this.onTap,
    this.onSheet,
    this.onOfficials,
  });

  final Fixture fixture;
  final String teamId;
  final DateTime now;

  /// My team's saved sheet for this match, if any.
  final TeamSheet? sheet;

  /// The appointed officials (clubs see them from 24 h before).
  final MatchOfficials? officials;
  final VoidCallback? onTap;

  /// Make, change or view the team sheet.
  final VoidCallback? onSheet;
  final VoidCallback? onOfficials;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    final kickoff = f.kickoffAt!.toLocal();
    final today = _sameDay(kickoff, now.toLocal());
    final started = !kickoff.isAfter(now);
    final home = f.isHome(teamId);
    final juvenile = f.ageGroup != null;
    final due = f.sheetDueAt!;
    final locked = !due.isAfter(now);
    final kit = f.kitOf(teamId);
    final group = f.ageGroup == null ? '' : '${f.ageGroup!.label} · ';
    const white = TextStyle(color: Colors.white);
    final soft = white.copyWith(fontSize: 10.5, color: Colors.white70);

    // The bright colours in both modes (Isaac, 21 Dec 2026)
    final colours = !today
        ? AppColors.heroGradient
        : juvenile
        ? AppColors.todayVioletGradient
        : AppColors.todayGradient;

    Widget side(FixtureSide s) => Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              color: AppColors.glassWhite,
              shape: BoxShape.circle,
            ),
            child: FixtureCrest(side: s, size: 44),
          ),
          const SizedBox(height: 5),
          Text(
            s.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: white.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );

    // The team sheet box: gold while it waits, green once saved
    final saved = sheet != null;
    final (sheetTop, sheetWord, sheetTone) = locked
        ? (
            saved ? 'Locked' : 'Closed',
            saved ? 'view sheet ›' : 'no sheet',
            HeroGlassTone.glass,
          )
        : today
        ? (
            formatTime(due),
            'sheet locks ›',
            saved ? HeroGlassTone.green : HeroGlassTone.gold,
          )
        : saved
        ? ('Saved', 'team sheet ›', HeroGlassTone.green)
        : (
            formatShortDate(due).substring(0, 3),
            'sheet due ›',
            HeroGlassTone.gold,
          );

    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colours,
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Stack(
        children: [
          // The soft ring of today's next-match card (Isaac)
          Positioned(
            right: -50,
            top: -60,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                  width: 24,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (today) ...[const LiveDot(), const SizedBox(width: 6)],
                    Expanded(
                      child: Text(
                        today
                            ? 'Match day today · $group'
                                  'Matchday ${f.round}'
                            : 'Next match · ${group}Matchday ${f.round}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    side(f.home),
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              !today
                                  ? formatTime(kickoff)
                                  : started
                                  ? 'Under way'
                                  : timeToKickoff(kickoff, now),
                              style: white.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            !today
                                ? formatShortDate(kickoff)
                                : started
                                ? 'kicked off ${formatTime(kickoff)}'
                                : 'to kick-off · ${formatTime(kickoff)}',
                            style: soft,
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.glassWhite,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              home ? 'HOME' : 'AWAY',
                              style: white.copyWith(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    side(f.away),
                  ],
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: HeroGlass(
                          top: KitMini(kit: kit.kit),
                          word: kit.slot.label.toLowerCase(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: HeroGlass(
                          key: const ValueKey('heroSheet'),
                          top: Text(sheetTop),
                          word: sheetWord,
                          tone: sheetTone,
                          onTap: onSheet,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: today
                            ? HeroGlass(
                                top: Text(
                                  '${officials?.count ?? 0} of '
                                  '${OfficialPlace.values.length}',
                                ),
                                word: 'officials ›',
                                onTap: onOfficials,
                              )
                            : HeroGlass(top: Text(f.venue), word: 'ground'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: onTap != null,
      label:
          '${today ? 'Match day today' : 'Next match'}: ${f.home.name} '
          'versus ${f.away.name}, ${formatShortDate(kickoff)} '
          '${formatTime(kickoff)}, ${home ? 'home' : 'away'}, ${f.venue}',
      child: GestureDetector(onTap: onTap, child: card),
    );
  }
}

enum HeroGlassTone { glass, gold, green }

/// One glass box on the next-match card: something on top, a small word
/// under it (S11d: the referee's next-match card too).
class HeroGlass extends StatelessWidget {
  const HeroGlass({
    super.key,
    required this.top,
    required this.word,
    this.tone = HeroGlassTone.glass,
    this.onTap,
  });

  final Widget top;
  final String word;
  final HeroGlassTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (background, ink, wordInk) = switch (tone) {
      HeroGlassTone.gold => (
        dark ? AppColors.darkGoldGlass : AppColors.goldBg,
        dark ? AppColors.darkGoldGlassInk : AppColors.pendingText,
        dark ? AppColors.darkGoldGlassInk : AppColors.pendingText,
      ),
      HeroGlassTone.green => (
        AppColors.glassGreen,
        AppColors.glassGreenInk,
        AppColors.glassGreenInk,
      ),
      HeroGlassTone.glass => (
        AppColors.glassWhite,
        Colors.white,
        Colors.white70,
      ),
    };
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          DefaultTextStyle.merge(
            style: TextStyle(
              color: ink,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: top,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(word, style: TextStyle(color: wordInk, fontSize: 10)),
          ),
        ],
      ),
    );
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? body
          : Semantics(
              button: true,
              child: InkWell(onTap: onTap, child: body),
            ),
    );
  }
}

/// The kit for a match, 26 px high: a small shirt and shorts in its
/// colours, or (a kit from photos) the shirt and shorts photos at the
/// smallest size.
class KitMini extends StatelessWidget {
  const KitMini({super.key, required this.kit});

  final Kit kit;

  @override
  Widget build(BuildContext context) {
    final photos = kit.photos;
    if (photos == null) {
      return SizedBox(
        height: 26,
        child: Center(
          child: KitPreview(
            kit: kit,
            width: 25,
            socks: false,
            outlineColor: Colors.white54,
          ),
        ),
      );
    }
    Widget photo(String? url) => Container(
      width: 22,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Colors.white60, width: 1.5),
      ),
      child: url == null || url.isEmpty
          ? null
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
    );
    return SizedBox(
      height: 26,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [photo(photos.shirt.url), photo(photos.shorts.url)],
      ),
    );
  }
}

/// 2 · Your season: "Matchday 4 of 18", the last results as W / D / L
/// ("?" until Phase 4's reports), played, to play and postponed ›.
class SeasonGlanceCard extends StatelessWidget {
  const SeasonGlanceCard({
    super.key,
    required this.label,
    required this.round,
    required this.rounds,
    required this.played,
    required this.toPlay,
    required this.postponed,
    required this.last,
    required this.teamId,
    this.violet = false,
    this.onPostponed,
  });

  /// "Royal Unique FC · Division League"
  final String label;
  final int round;
  final int rounds;
  final int played;
  final int toPlay;
  final int postponed;

  /// The last results, oldest first (at most 3).
  final List<Fixture> last;
  final String teamId;

  /// Juvenile: the violet card.
  final bool violet;
  final VoidCallback? onPostponed;

  @override
  Widget build(BuildContext context) {
    return SummaryCard(
      key: const ValueKey('seasonCard'),
      label: label,
      big: 'Matchday $round',
      small: 'of $rounds',
      watermark: AppIcons.teamCrest,
      colors: violet ? AppColors.violetGradient : null,
      pill: last.isEmpty
          ? const Text(
              'No matches played yet',
              style: TextStyle(color: Colors.white70, fontSize: 11),
            )
          : Row(
              children: [
                for (final f in last) ...[
                  ResultCircle(
                    // Scores come with Phase 4's reports
                    mark: ResultMark.of(f, teamId, null),
                    size: 26,
                    ring: true,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  'last ${last.length}',
                  style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                ),
              ],
            ),
      glass: [
        GlassFact(number: '$played', word: 'played'),
        GlassFact(number: '$toPlay', word: 'to play'),
        GlassFact(
          number: '$postponed',
          word: 'postponed',
          red: postponed > 0,
          arrow: postponed > 0,
          onTap: postponed > 0 ? onPostponed : null,
        ),
      ],
    );
  }
}
