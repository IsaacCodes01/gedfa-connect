import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/league_glance.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/renamed_pill.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';

/// One match as its own card (MT-d, mockup MT4): both crests big with the
/// names under them, the kick-off in the middle with the day under it, and
/// at the bottom the ground and how the officials stand. A postponed match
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
  });

  final Fixture fixture;

  /// Before the ground (MT-j, the team's cards: HOME or AWAY).
  final Widget? tag;

  /// In place of the officials pill (MT-j: the team sheet).
  final Widget? status;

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

    final state = officialsStateOf(widget.officials);
    final officialsPill = switch (state) {
      OfficialsState.set => const TonePill(
        'Officials set',
        PillTone.green,
        icon: Icons.sports_rounded,
      ),
      OfficialsState.part => TonePill(
        '${widget.officials!.count} of ${OfficialPlace.values.length} '
        'officials',
        PillTone.gold,
        icon: Icons.sports_outlined,
      ),
      OfficialsState.noReferee => const TonePill(
        'No referee yet',
        PillTone.gold,
        icon: Icons.sports_outlined,
      ),
    };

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
                    : widget.status != null
                    ? widget.status!
                    : widget.showOfficials
                    ? officialsPill
                    : const SizedBox.shrink(),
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
    this.toSet = 0,
    this.onOfficials,
  });

  final String title;
  final String? dates;

  /// A small grey number after the title ("Postponed 1").
  final int? count;

  /// Matches of the round whose officials aren't all set.
  final int toSet;
  final VoidCallback? onOfficials;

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
                    Flexible(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (count != null) ...[
                      const SizedBox(width: 8),
                      Container(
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
                          '$count',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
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
