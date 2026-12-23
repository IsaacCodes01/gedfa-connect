import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/renamed_pill.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';

/// One match as its own card (MT-d, mockup MT4): both crests big with the
/// names under them, the kick-off in the middle with the day under it, and
/// at the bottom the ground. S11d (Isaac, 23 Dec 2026): the main referee's
/// name on a line under the teams ([RefereeLine]), instead of the officials
/// pill ("Officials set", "2 of 5 officials"). A postponed match
/// has a red edge, a red TBC and its reason; a cancelled one is faded.
/// Juvenile lists add the match length and who may play up.
class MatchCard extends StatefulWidget {
  const MatchCard({
    super.key,
    required this.fixture,
    this.officials,
    this.showOfficials = true,
    this.showJuvenileRules = false,
    this.query = '',
    this.onTap,
    this.tag,
    this.status,
    this.refereeLine,
  });

  final Fixture fixture;

  /// Before the ground (MT-j, the team's cards: HOME or AWAY).
  final Widget? tag;

  /// On the right of the ground (MT-j: the team sheet; S11d: "You:
  /// Referee").
  final Widget? status;

  /// S11d: the line under the teams. Without it, a card given [officials]
  /// (the FA's) draws the referee's name, or "No referee yet".
  final Widget? refereeLine;

  /// The match's appointments (null = none yet).
  final MatchOfficials? officials;

  /// False while the season's officials are still loading.
  final bool showOfficials;
  final bool showJuvenileRules;

  /// The search's words, marked in the team names.
  final String query;
  final VoidCallback? onTap;

  @override
  State<MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<MatchCard> {
  /// The renamed team whose note is open (JSc2), if any
  String? _openTeamId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final f = widget.fixture;
    final kickoff = f.kickoffAt;
    final off = f.isPostponed || f.isCancelled;
    final group = f.ageGroup;
    final renamed = f.renamedSides;
    final open = renamed.where((r) => r.$1.id == _openTeamId).firstOrNull;
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    final red = dark ? AppColors.darkRejectedText : AppColors.rejectedText;
    final why = (f.note ?? '').trim();

    final Widget time;
    if (kickoff == null || f.isPostponed) {
      time = _TimeBox(
        colour: dark ? AppColors.darkRejectedBg : AppColors.rejectedBg,
        child: Text(
          'TBC',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: red,
          ),
        ),
      );
    } else {
      // "3:00" big, "PM" small
      final words = formatTime(kickoff).split(' ');
      time = _TimeBox(
        colour: dashboardTrack(context),
        child: Text.rich(
          TextSpan(
            text: words.first,
            children: [
              TextSpan(
                text: ' ${words.last.toUpperCase()}',
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      );
    }

    // S11d: the main referee's name (the FA's cards work it out here)
    final referee = widget.officials?[OfficialPlace.referee];
    final refereeLine = off
        ? null
        : widget.refereeLine ??
              (!widget.showOfficials
                  ? null
                  : referee == null
                  ? const RefereeLine.none()
                  : RefereeLine(referee.name));

    final card = EdgeCard(
      edge: f.isPostponed ? CardEdge.bad : null,
      onTap: widget.onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (renamed.isNotEmpty) ...[
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final (side, previous) in renamed)
                  RenamedPill(
                    side: side,
                    previous: previous,
                    open: _openTeamId == side.id,
                    onTap: () => setState(
                      () =>
                          _openTeamId = _openTeamId == side.id ? null : side.id,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Row(
            children: [
              Expanded(
                child: _Side(side: f.home, query: widget.query),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 74),
                child: Column(
                  children: [
                    time,
                    const SizedBox(height: 4),
                    Text(
                      kickoff == null || f.isPostponed
                          ? 'New date to come'
                          : formatShortDate(kickoff),
                      style: muted.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Side(side: f.away, query: widget.query),
              ),
            ],
          ),
          if (refereeLine != null) ...[const SizedBox(height: 8), refereeLine],
          if (off && why.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 14, color: red),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(why, style: TextStyle(fontSize: 11, color: red)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          const DashedLine(),
          const SizedBox(height: 9),
          Row(
            children: [
              if (widget.tag != null) ...[
                widget.tag!,
                const SizedBox(width: 8),
              ],
              Icon(
                Icons.location_on_outlined,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  f.venue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
              ),
              const SizedBox(width: 6),
              if (group != null) ...[
                TonePill(group.label, PillTone.violet),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: f.isPostponed
                    ? const TonePill('Postponed', PillTone.red)
                    : f.isCancelled
                    ? const TonePill('Cancelled', PillTone.red)
                    : widget.status ?? const SizedBox.shrink(),
              ),
            ],
          ),
          if (widget.showJuvenileRules && group != null) ...[
            const SizedBox(height: 6),
            Text(
              [group.matchLengthText, ?group.playUpText].join(' · '),
              style: muted.copyWith(fontSize: 10.5),
            ),
          ],
          // The pill's note, under the card (no pop-up)
          if (open != null) ...[
            const SizedBox(height: 10),
            RenamedNote(
              side: open.$1,
              previous: open.$2,
              isHome: f.isHome(open.$1.id),
              onClose: () => setState(() => _openTeamId = null),
            ),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: widget.onTap != null,
        label:
            '${f.home.name} versus ${f.away.name}, '
            '${kickoff == null || f.isPostponed ? 'date to come' : '${formatShortDate(kickoff)} ${formatTime(kickoff)}'}'
            ', ${f.venue}'
            '${f.isPostponed ? ', postponed' : ''}'
            '${f.isCancelled ? ', cancelled' : ''}'
            '${[for (final (side, previous) in renamed) ', ${side.name} was ${previous.name}'].join()}',
        child: Opacity(opacity: f.isCancelled ? 0.6 : 1, child: card),
      ),
    );
  }
}

/// S11d (Isaac, 23 Dec 2026): the main referee on a match card, under the
/// teams: a violet whistle, "Referee Kwame Addo". Gold "No referee yet"
/// while nobody is appointed; grey "Referee named the day before" for a
/// club, which sees the officials only from 24 hours before kick-off.
class RefereeLine extends StatelessWidget {
  const RefereeLine(String this.name, {super.key}) : _kind = _RefKind.named;

  const RefereeLine.none({super.key}) : name = null, _kind = _RefKind.none;

  const RefereeLine.later({super.key}) : name = null, _kind = _RefKind.later;

  final String? name;
  final _RefKind _kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = scheme.onSurfaceVariant;
    final gold = dark ? AppColors.darkPendingText : AppColors.pendingText;
    final violet = dark ? AppColors.darkVioletInk : AppColors.violetInk;
    final (icon, iconColour, words) = switch (_kind) {
      _RefKind.named => (Icons.sports_rounded, violet, null),
      _RefKind.none => (Icons.sports_outlined, gold, 'No referee yet'),
      _RefKind.later => (
        Icons.sports_outlined,
        muted,
        'Referee named the day before',
      ),
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 15, color: iconColour),
        const SizedBox(width: 5),
        Flexible(
          child: words != null
              ? Text(
                  words,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _kind == _RefKind.none ? gold : muted,
                    fontWeight: _kind == _RefKind.none ? FontWeight.w600 : null,
                  ),
                )
              : Text.rich(
                  TextSpan(
                    text: 'Referee ',
                    children: [
                      TextSpan(
                        text: name,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
        ),
      ],
    );
  }
}

enum _RefKind { named, none, later }

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.colour, required this.child});

  final Color colour;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: colour,
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );
}

/// A crest over the team's name (two lines at most).
class _Side extends StatelessWidget {
  const _Side({required this.side, required this.query});

  final FixtureSide side;
  final String query;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FixtureCrest(side: side, size: 40),
      const SizedBox(height: 5),
      HighlightText(
        side.name,
        query: query,
        maxLines: 2,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
    ],
  );
}

/// The dashed line above a card's ground and officials (and a result
/// card's ground).
class DashedLine extends StatelessWidget {
  const DashedLine({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 1,
    width: double.infinity,
    child: CustomPaint(painter: _DashPainter(dashboardBorder(context))),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0.5), Offset(x + 4, 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.colour != colour;
}

/// "Matchday 4" with its days under it, and on the right a pill that opens
/// Appoint officials for the round (MT-d): light gold "Officials · 2 to
/// set" while matches still need officials, blue "Officials set" when
/// every match has all five. Without [onOfficials] it is a plain heading
/// ("Postponed" with a count).
class MatchdayHeading extends StatelessWidget {
  const MatchdayHeading({
    super.key,
    required this.title,
    this.dates,
    this.count,
    this.chip,
    this.trailing,
    this.toSet = 0,
    this.onOfficials,
  });

  final String title;
  final String? dates;

  /// A small grey number after the title ("Postponed 1").
  final int? count;

  /// Words in the same small pill after the title (S11d: "Division ·
  /// Matchday 4").
  final String? chip;

  /// On the right (S11d: the grey "Played" tag).
  final Widget? trailing;

  /// Matches of the round whose officials aren't all set.
  final int toSet;
  final VoidCallback? onOfficials;

  Widget _title() => Text(
    title,
    maxLines: chip == null ? null : 1,
    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final onOfficials = this.onOfficials;
    final (bg, ink) = toSet > 0
        ? (dark
              ? (AppColors.darkPendingBg, AppColors.darkPendingText)
              : (AppColors.goldBg, AppColors.pendingText))
        : (dark
              ? (AppColors.darkNavPill, AppColors.darkLink)
              : (AppColors.navPill, AppColors.deepBlue));
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // With a chip the title keeps its size and the chip
                    // shortens (S11d: "Wed 16 Dec" beside a long chip)
                    if (chip == null) Flexible(child: _title()) else _title(),
                    if ((count?.toString() ?? chip) case final words?) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surface,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: dashboardBorder(context)),
                          ),
                          child: Text(
                            words,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (dates != null)
                  Text(
                    dates!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing case final trailing?) ...[
            const SizedBox(width: 8),
            trailing,
          ],
          if (onOfficials != null)
            Flexible(
              child: Material(
                color: bg,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onOfficials,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sports_outlined, size: 15, color: ink),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            toSet > 0
                                ? 'Officials · $toSet to set'
                                : 'Officials set',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 15, color: ink),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
