import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/utils/date_format.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/match_card_parts.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/team_home_widgets.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/domain/match_result.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';
import 'package:gedfa_connect/features/officials/domain/referee_home.dart'
    show timeLeft;
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';
import 'package:gedfa_connect/features/team_sheets/domain/sheet_status.dart';
import 'package:gedfa_connect/features/team_sheets/domain/team_sheet.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';

// HT4 (mockup ht-home-screens.html, Team admin): the cards of match day.

/// Our outfield kit and our goalkeeper's in [f].
({Kit kit, String words, bool ours}) _outfield(Fixture f, String teamId) {
  final k = f.kitOf(teamId);
  return (kit: k.kit, words: 'You: ${k.slot.label.toLowerCase()}', ours: true);
}

Kit _keeperKit(Fixture f, String teamId) =>
    (f.isHome(teamId) ? f.kits.homeGk : f.kits.awayGk).kit;

/// Both of them side by side, big.
class OurKits extends StatelessWidget {
  const OurKits({super.key, required this.fixture, required this.teamId});

  final Fixture fixture;
  final String teamId;

  @override
  Widget build(BuildContext context) => KitPair(
    left: _outfield(fixture, teamId),
    right: (
      kit: _keeperKit(fixture, teamId),
      words: 'Your goalkeeper',
      ours: true,
    ),
  );
}

/// The starting eleven in a row, in their kit and with their numbers for
/// this match: the goalkeeper first, then by number.
class ElevenShirts extends StatelessWidget {
  const ElevenShirts({
    super.key,
    required this.fixture,
    required this.teamId,
    required this.sheet,
  });

  final Fixture fixture;
  final String teamId;
  final TeamSheet sheet;

  static const _shirt = 28.0;
  static const _gap = 2.0;
  static const _afterKeeper = 6.0;

  @override
  Widget build(BuildContext context) {
    final keeper = sheet.goalkeeperId;
    final others = [
      for (final id in sheet.starters)
        if (id != keeper) id,
    ]..sort((a, b) => (sheet.numbers[a] ?? 100) - (sheet.numbers[b] ?? 100));
    final inGoal = sheet.starters.contains(keeper);
    final ids = [if (inGoal) keeper!, ...others];
    final outfield = fixture.kitOf(teamId).kit;

    // Small shirts that shrink with the card, so the row fits an iPhone SE
    // and stays small on a laptop
    return Semantics(
      container: true,
      label:
          'Starting: ${[for (final id in ids) ?sheet.numbers[id]].join(', ')}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            for (final (i, id) in ids.indexed) ...[
              if (i > 0)
                SizedBox(width: i == 1 && inGoal ? _gap + _afterKeeper : _gap),
              NumberedShirt(
                key: ValueKey('shirt-$id'),
                kit: i == 0 && inGoal ? _keeperKit(fixture, teamId) : outfield,
                number: sheet.numbers[id],
                width: _shirt,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Where our match of today stands, and the one thing to do now: make the
/// sheet, change it, see theirs, wait for the score, see the match.
class TeamMatchDayCard extends ConsumerWidget {
  const TeamMatchDayCard({
    super.key,
    required this.fixture,
    required this.teamId,
    required this.now,
    required this.sheet,
    required this.hasLast,
    this.remindedAt,
  });

  final Fixture fixture;
  final String teamId;
  final DateTime now;
  final TeamSheet? sheet;

  /// There is a sheet of another match to start from.
  final bool hasLast;

  /// When GEDFA tapped Remind (the button comes with the FA's Home, HT6).
  final DateTime? remindedAt;

  /// This card already shows our kits, so Today doesn't.
  static bool showsKits(Fixture f, TeamSheet? sheet, DateTime now) =>
      now.isBefore(f.kickoffAt!) && sheet != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final status = SheetStatus.of(f, sheet, now);
    final result = f.result;
    void open(String route) => context.open(route);

    // ---------- After it, or while they play ----------
    if (result != null) {
      final score = result.counted;
      return MatchStateCard(
        fixture: f,
        big: score == null ? '–' : scoreText(score),
        small: result.isFinished ? 'full time' : 'not finished',
        icon: Icons.sports_score_rounded,
        tone: AccentTone.grey,
        title: score == null ? 'The FA decides the result' : 'The score is in',
        detail: score == null
            ? result.labels.first
            : result.isApproved
            ? 'The FA approved the report: scorers and cards are open'
            : 'Scorers and cards open when the FA approves the report',
        button: FilledButton.tonal(
          onPressed: () => open(Routes.teamMatchResult(f.id)),
          child: const OneLine(Text('See the match')),
        ),
      );
    }
    if (!now.isBefore(f.kickoffAt!)) {
      final over = f.isPlayed(now);
      return MatchStateCard(
        fixture: f,
        big: formatTime(f.kickoffAt!).split(' ').first,
        small: 'kicked off',
        icon: over ? Icons.hourglass_top_rounded : Icons.sports_soccer_rounded,
        tone: over ? AccentTone.grey : AccentTone.blue,
        title: over ? "Waiting for the referee's report" : 'The match is on',
        detail: 'The score comes here when the referee sends the report',
      );
    }

    // ---------- Before the lock, nothing saved: the red edge ----------
    if (status.state == SheetState.notStarted) {
      return _NotStarted(
        fixture: f,
        remindedAt: remindedAt,
        onMake: () => open(Routes.teamSheet(f.id)),
        onLast: hasLast
            ? () => open(Routes.teamSheet(f.id, fromLast: true))
            : null,
      );
    }

    final left = timeLeft(status.isOpen ? status.due! : f.kickoffAt!, now);
    final time = '${left.hours}:${left.minutes.toString().padLeft(2, '0')}';
    final kits = Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OurKits(fixture: f, teamId: teamId),
    );

    // ---------- Saved: our eleven in their shirts ----------
    if (status.state == SheetState.saved) {
      return MatchStateCard(
        fixture: f,
        big: time,
        small: 'until it locks',
        icon: Icons.task_alt_rounded,
        tone: AccentTone.green,
        title: 'Team sheet saved · ${sheet!.playerCount} players',
        detail: 'You can change it until ${formatTime(status.due!)}',
        extra: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            kits,
            Divider(height: 1, color: dashboardBorder(context)),
            const SizedBox(height: 10),
            ElevenShirts(fixture: f, teamId: teamId, sheet: sheet!),
          ],
        ),
        button: FilledButton.icon(
          onPressed: () => open(Routes.teamSheet(f.id, check: true)),
          icon: const Icon(Icons.visibility_rounded, size: 20),
          label: const OneLine(Text('View sheet')),
        ),
        second: FilledButton.tonal(
          onPressed: () => open(Routes.teamSheet(f.id)),
          child: const OneLine(Text('Change')),
        ),
      );
    }

    // ---------- Locked: now we may see theirs ----------
    final them = f.opponentOf(teamId);
    final theirName = "${them.name}'${them.name.endsWith('s') ? '' : 's'}";
    final mine = sheet != null;
    final theirs = f.lockedViewsOpen(now)
        ? ref.watch(teamSheetProvider((f.id, them.id)))
        : null;
    final (title, detail) = switch (theirs) {
      AsyncValue(value: final s?) => (
        mine ? 'Both sheets are locked' : 'You saved no team sheet',
        'Now you can see $theirName '
            '${s.playerCount}',
      ),
      AsyncValue(hasError: true) => (
        mine ? 'Your sheet is locked' : 'You saved no team sheet',
        "${them.name}: their sheet couldn't be read",
      ),
      AsyncValue(hasValue: true) => (
        mine ? 'Your sheet is locked' : 'No team sheets',
        '${them.name} saved no team sheet',
      ),
      _ => (
        mine ? 'Your sheet is locked' : 'You saved no team sheet',
        'Their sheet opens to you in a moment',
      ),
    };
    return MatchStateCard(
      fixture: f,
      big: time,
      small: 'to kick-off',
      icon: mine ? Icons.lock_rounded : Icons.error_rounded,
      tone: mine ? AccentTone.grey : AccentTone.red,
      title: title,
      detail: detail,
      extra: mine ? kits : null,
      button: theirs?.value != null
          ? FilledButton.icon(
              onPressed: () => open(Routes.teamMatchSheet(f.id, them.id)),
              icon: const Icon(Icons.visibility_rounded, size: 20),
              label: OneLine(Text('See $theirName sheet')),
            )
          : mine
          ? FilledButton.icon(
              onPressed: () => open(Routes.teamSheet(f.id, check: true)),
              icon: const Icon(Icons.visibility_rounded, size: 20),
              label: const OneLine(Text('View your sheet')),
            )
          : null,
    );
  }
}

/// "Team sheet: not started", with a red edge and the two ways to start.
class _NotStarted extends StatelessWidget {
  const _NotStarted({
    required this.fixture,
    required this.remindedAt,
    required this.onMake,
    required this.onLast,
  });

  final Fixture fixture;
  final DateTime? remindedAt;
  final VoidCallback onMake;
  final VoidCallback? onLast;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return EdgeCard(
      edge: CardEdge.bad,
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AccentIcon(
                icon: Icons.assignment_late_rounded,
                tone: AccentTone.red,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Team sheet: not started',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'It locks at ${formatTime(fixture.sheetDueAt!)}. After '
                      'that nobody can make or change it.',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (remindedAt case final at?) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: dashboardBorder(context)),
            _Fact(
              Icons.notifications_active_rounded,
              'GEDFA reminded you at ${formatTime(at)}',
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onMake,
            icon: const Icon(Icons.edit_note_rounded, size: 22),
            label: const OneLine(Text('Make team sheet')),
          ),
          if (onLast != null) ...[
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: onLast,
              icon: const Icon(Icons.content_copy_rounded, size: 20),
              label: const OneLine(Text('Start from last sheet')),
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text, {this.trailing});

  final IconData icon;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 9),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
        if (trailing case final t?) ...[const SizedBox(width: 8), t],
      ],
    ),
  );
}

/// "Can't play today": the suspended, then the injured and unavailable.
/// The players are named by the club's own usual numbers.
class CantPlayToday extends StatelessWidget {
  const CantPlayToday({
    super.key,
    required this.out,
    required this.onAll,
    this.top = 20,
  });

  final List<PlayerOut> out;
  final VoidCallback onAll;
  final double top;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DashboardSectionTitle(
        title: "Can't play today",
        trailing: '${out.length == 1 ? '1 player' : '${out.length} players'} ›',
        onTap: onAll,
        top: top,
      ),
      TeamNeedsCard(
        rows: [
          for (final o in out.take(5))
            TeamNeedRow(
              icon: o.isSuspended
                  ? Icons.gavel_rounded
                  : o.word == 'injured'
                  ? Icons.healing_rounded
                  : Icons.person_off_rounded,
              tone: o.isSuspended ? AccentTone.red : AccentTone.gold,
              label: '${o.player.jerseyNo} ${o.player.fullName}',
              detail: o.reason,
              onTap: () => context.open(
                o.isSuspended
                    ? Routes.player(o.player.id)
                    : Routes.teamPlayerProfile(o.player.id),
              ),
            ),
        ],
      ),
    ],
  );
}

/// "Today": our two kits (when the card above doesn't show them), the
/// kick-off, the ground with Directions, and the referee.
class TodayFacts extends ConsumerWidget {
  const TodayFacts({
    super.key,
    required this.fixture,
    required this.teamId,
    required this.now,
    required this.kits,
  });

  final Fixture fixture;
  final String teamId;
  final DateTime now;
  final bool kits;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = fixture;
    final officials = MatchOfficials.clubsMaySee(f, now)
        ? ref.watch(matchOfficialsProvider(f.id))
        : null;
    final referee = officials?.value?[OfficialPlace.referee];
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (kits) ...[
            OurKits(fixture: f, teamId: teamId),
            Divider(height: 1, color: dashboardBorder(context)),
          ],
          _Fact(Icons.schedule_rounded, 'Kick-off ${formatTime(f.kickoffAt!)}'),
          _Fact(
            Icons.location_on_outlined,
            f.venue,
            trailing: DirectionsButton(venue: f.venue),
          ),
          if (officials != null && officials.hasValue)
            _Fact(
              Icons.sports_rounded,
              'Referee: ${referee?.name ?? 'not named yet'}',
            ),
        ],
      ),
    );
  }
}

/// The club's match after today, in one line.
class NextUpCard extends StatelessWidget {
  const NextUpCard({super.key, required this.fixture, required this.teamId});

  final Fixture fixture;
  final String teamId;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    String name(FixtureSide s) => s.id == teamId ? s.shortName : s.name;
    return DashboardCard(
      onTap: () => context.open(Routes.teamMatch(f.id)),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          FixtureCrest(side: f.home, size: 36),
          const SizedBox(width: 3),
          FixtureCrest(side: f.away, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${name(f.home)} v ${name(f.away)}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${f.competitionLabel} · ${formatTime(f.kickoffAt!)} · '
                  '${f.venue}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
