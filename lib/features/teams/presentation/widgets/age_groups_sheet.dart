import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/features/fixtures/data/fixture_repository.dart';
import 'package:gedfa_connect/features/players/data/player_repository.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/teams/data/age_groups_repository.dart';
import 'package:gedfa_connect/features/teams/domain/juvenile_groups.dart';
import 'package:gedfa_connect/features/teams/domain/team.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/age_group_chips.dart';

/// "Juvenile age groups" slides up (HT3): the club asks GEDFA, or the FA
/// changes them itself ([isFa]). A tap on a group that can't change says
/// why under the boxes. [onSave] does the work while the sheet is open, so
/// nothing chosen is lost when it fails. True when it was saved.
Future<bool> showAgeGroupsSheet(
  BuildContext context, {
  required Team team,
  required bool isFa,
  required Future<void> Function(List<AgeGroup> groups) onSave,
}) async {
  final saved = await showSlideUpSheet<bool>(
    context,
    builder: (_) => _AgeGroupsSheet(team: team, isFa: isFa, onSave: onSave),
  );
  return saved ?? false;
}

class _AgeGroupsSheet extends ConsumerStatefulWidget {
  const _AgeGroupsSheet({
    required this.team,
    required this.isFa,
    required this.onSave,
  });

  final Team team;
  final bool isFa;
  final Future<void> Function(List<AgeGroup> groups) onSave;

  @override
  ConsumerState<_AgeGroupsSheet> createState() => _AgeGroupsSheetState();
}

class _AgeGroupsSheetState extends ConsumerState<_AgeGroupsSheet> {
  late final List<AgeGroup> _now = widget.team.ageGroups;
  late final Set<AgeGroup> _chosen = {..._now};
  String? _problem;
  bool _busy = false;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await widget.onSave(JuvenileGroups.inOrder(_chosen));
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _problem = appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final players = ref.watch(
      widget.isFa ? allPlayersProvider : teamPlayersProvider,
    );
    final matches = ref.watch(
      widget.isFa ? seasonFixturesProvider : myFixturesProvider,
    );
    final fixtures = matches.value ?? const [];
    final use = AgeGroupUse.of(
      widget.team.id,
      players: players.value ?? const [],
      matches: fixtures,
    );
    final published = {
      ...?ref.watch(publishedGroupsProvider).value,
      ...JuvenileGroups.publishedIn(fixtures),
    };

    String noteFor(AgeGroup g) {
      if (published.contains(g)) return 'published';
      if (!_now.contains(g)) return 'new';
      if (!players.hasValue) return '…';
      final count = use[g]!.players;
      return count == 0
          ? 'no players'
          : '$count ${count == 1 ? 'player' : 'players'}';
    }

    void toggle(AgeGroup g) {
      // Putting it back as it was is always fine
      final goesBack = _chosen.contains(g) != _now.contains(g);
      final why = goesBack
          ? null
          : whyGroupIsFixed(
              g,
              entered: _now.contains(g),
              published: published,
              use: use[g]!,
            );
      setState(() {
        _problem = why;
        if (why == null && !_chosen.remove(g)) _chosen.add(g);
      });
    }

    final problem = _chosen.isEmpty ? noAgeGroupText : _problem;
    final ready = _chosen.isNotEmpty && !JuvenileGroups.same(_chosen, _now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Juvenile age groups',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          'Now: ${JuvenileGroups.text(_now)}. Tick what it should be.',
          style: TextStyle(fontSize: 12.5, color: muted),
        ),
        const SizedBox(height: 9),
        AgeGroupChips(
          chosen: _chosen,
          onToggle: _busy ? null : toggle,
          notes: {for (final g in AgeGroup.values) g: noteFor(g)},
        ),
        if (problem != null) AgeGroupProblem(problem),
        const SizedBox(height: 12),
        _UntilPublished(published: published),
        const SizedBox(height: 12),
        BusyButton(
          label: widget.isFa ? 'Save' : 'Ask GEDFA',
          busyLabel: widget.isFa ? 'Saving…' : 'Sending to the FA…',
          icon: widget.isFa ? Icons.check_rounded : Icons.send_rounded,
          busy: _busy,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}

/// The blue box: "Until the season is published / After that the age
/// groups are fixed". Each group by itself, so it names the ones that are.
class _UntilPublished extends StatelessWidget {
  const _UntilPublished({required this.published});

  final Set<AgeGroup> published;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (title, text) = published.isEmpty
        ? (
            'Until the season is published',
            'After that the age groups are fixed',
          )
        : (
            '${JuvenileGroups.text(published)} '
                '${published.length == 1 ? 'is' : 'are'} fixed',
            published.length == AgeGroup.values.length
                ? 'The season is published'
                : 'The season is published. The others can still change',
          );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AccentTone.blue.background(isDark),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lock_clock_rounded,
            color: AccentTone.blue.foreground(isDark),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(text, style: const TextStyle(fontSize: 12, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
