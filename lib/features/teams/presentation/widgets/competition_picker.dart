import 'package:flutter/material.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/juvenile_groups.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/age_group_chips.dart';
import 'package:gedfa_connect/features/settings/presentation/widgets/page_cards.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

IconData _iconFor(Competition competition) => switch (competition) {
      Competition.division => AppIcons.teamCrest,
      Competition.juvenile => Icons.groups_outlined,
    };

/// What the club ticked: its competitions, and for the Juvenile its age
/// groups (HT3; kept when Juvenile is unticked and ticked again).
typedef CompetitionChoice = ({
  Set<Competition> competitions,
  Set<AgeGroup> groups,
});

/// The two Competition cards on step 1; a ticked Juvenile card opens the
/// question "Which age groups do you have?" (HT3).
/// It is a FormField, so the Club form checks it together with the
/// text fields: no competition ticked, or Juvenile with no age group = the
/// form is not valid.
class CompetitionPicker extends FormField<CompetitionChoice> {
  CompetitionPicker({
    super.key,
    required CompetitionChoice initialValue,
    required ValueChanged<CompetitionChoice> onChanged,
    super.enabled,
  }) : super(
         initialValue: initialValue,
         validator: (value) =>
             value == null || value.competitions.isEmpty
             ? _noCompetition
             : value.competitions.contains(Competition.juvenile) &&
                   value.groups.isEmpty
             ? noAgeGroupText
             : null,
         builder: (field) {
           final value = field.value ?? initialValue;

           void change(CompetitionChoice next) {
             field.didChange(next);
             onChanged(next);
           }

           return _PickerBody(
             choice: value,
             enabled: field.widget.enabled,
             showError: field.hasError,
             onToggle: (competition) {
               final next = {...value.competitions};
               if (!next.remove(competition)) next.add(competition);
               change((competitions: next, groups: value.groups));
             },
             onToggleGroup: (group) {
               final next = {...value.groups};
               if (!next.remove(group)) next.add(group);
               change((competitions: value.competitions, groups: next));
             },
           );
         },
       );

  static const _noCompetition = 'Choose at least one competition.';
}

class _PickerBody extends StatelessWidget {
  const _PickerBody({
    required this.choice,
    required this.enabled,
    required this.showError,
    required this.onToggle,
    required this.onToggleGroup,
  });

  final CompetitionChoice choice;
  final bool enabled;
  final bool showError;
  final ValueChanged<Competition> onToggle;
  final ValueChanged<AgeGroup> onToggleGroup;

  Set<Competition> get selected => choice.competitions;

  /// The line under the cards: it follows the choice. Null while the
  /// Juvenile has no age group (its card says so in red).
  String? get _summary {
    if (!selected.contains(Competition.juvenile)) {
      return 'Your club will play in the Third Division.';
    }
    if (choice.groups.isEmpty) return null;
    final groups = JuvenileGroups.text(choice.groups);
    final sides = choice.groups.length == 1
        ? 'a $groups side'
        : '$groups sides';
    return selected.contains(Competition.division)
        ? 'Your club will have a senior side and $sides.'
        : 'Your club will have $sides.';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final summary = _summary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Competitions',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        Text(
          'Choose one or both',
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        for (final competition in Competition.values) ...[
          _CompetitionCard(
            competition: competition,
            selected: selected.contains(competition),
            onTap: enabled ? () => onToggle(competition) : null,
            below:
                competition == Competition.juvenile &&
                    selected.contains(competition)
                ? AgeGroupQuestion(
                    chosen: choice.groups,
                    onToggle: enabled ? onToggleGroup : null,
                  )
                : null,
          ),
          const SizedBox(height: 10),
        ],
        if (selected.isEmpty) ...[
          if (showError)
            Text(
              CompetitionPicker._noCompetition,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.w500,
              ),
            ),
        ] else if (summary != null)
          Text(
            summary,
            style:
                textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
      ],
    );
  }
}

class _CompetitionCard extends StatelessWidget {
  const _CompetitionCard({
    required this.competition,
    required this.selected,
    required this.onTap,
    this.below,
  });

  final Competition competition;
  final bool selected;
  final VoidCallback? onTap;

  /// The age groups, inside a ticked Juvenile card (HT3). Taps there never
  /// tick or untick the card itself.
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(16);

    return Material(
      color: selected ? scheme.primary.withValues(alpha: 0.08) : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outline,
          width: selected ? 2 : 1.5,
        ),
      ),
      child: _withBelow(
        Semantics(
          button: true,
          checked: selected,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              // The age groups' line comes closer (mockup: 13 px)
              padding: EdgeInsets.fromLTRB(14, 14, 14, below == null ? 14 : 1),
              child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AppIcon(_iconFor(competition), color: scheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        competition.label,
                        style: textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        competition.description,
                        style: textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: selected ? scheme.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    border: selected
                        ? null
                        : Border.all(color: scheme.outline, width: 2),
                  ),
                  child: selected
                      ? Icon(Icons.check_rounded,
                          size: 16, color: scheme.onPrimary)
                      : null,
                ),
              ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _withBelow(Widget card) {
    final below = this.below;
    if (below == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card,
        Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: below),
      ],
    );
  }
}

/// "Division" in blue and one violet pill per age group, "Juvenile U13":
/// the Competitions row on Team profile and the FA's team page (HT3).
class CompetitionPills extends StatelessWidget {
  const CompetitionPills({
    super.key,
    required this.competitions,
    required this.ageGroups,
  });

  final Set<Competition> competitions;
  final List<AgeGroup> ageGroups;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (competitions.contains(Competition.division))
          const TonePill('Division', PillTone.blue),
        for (final group in ageGroups)
          TonePill('Juvenile ${group.label}', PillTone.violet),
      ],
    ),
  );
}

/// Read-only chips for Review and Status, e.g. "Division" and
/// "Juvenile · U13 · U17" (the age groups the club entered).
class CompetitionChips extends StatelessWidget {
  const CompetitionChips({
    super.key,
    required this.competitions,
    required this.ageGroups,
    this.center = false,
  });

  final Set<Competition> competitions;
  final Iterable<AgeGroup> ageGroups;
  final bool center;

  String _text(Competition competition) {
    if (competition != Competition.juvenile) return competition.label;
    return ['Juvenile', ...JuvenileGroups.toList(ageGroups)].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w600,
        );

    return Wrap(
      alignment: center ? WrapAlignment.center : WrapAlignment.start,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final competition in Competition.values)
          if (competitions.contains(competition))
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(_iconFor(competition), size: 15, color: scheme.primary),
                  const SizedBox(width: 6),
                  Text(_text(competition), style: style),
                ],
              ),
            ),
      ],
    );
  }
}