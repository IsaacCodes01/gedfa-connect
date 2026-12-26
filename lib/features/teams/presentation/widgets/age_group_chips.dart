import 'package:flutter/material.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';

/// What the forms say when Juvenile is ticked with no age group (HT3).
const noAgeGroupText = 'Choose at least one age group.';

/// Three big boxes side by side, U13 · U15 · U17 (HT3, "Age groups"): a
/// tick and full blue when chosen, with a small line under each ("13 or
/// under", "14 players", "new").
class AgeGroupChips extends StatelessWidget {
  const AgeGroupChips({
    super.key,
    required this.chosen,
    required this.onToggle,
    this.notes = const {},
  });

  final Iterable<AgeGroup> chosen;

  /// Null: can't be tapped (saving)
  final ValueChanged<AgeGroup>? onToggle;

  /// The small line, when it isn't "13 or under"
  final Map<AgeGroup, String> notes;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final group in AgeGroup.values) ...[
          if (group != AgeGroup.values.first) const SizedBox(width: 8),
          Expanded(
            child: _Chip(
              label: group.label,
              note: notes[group] ?? '${group.maxAge} or under',
              chosen: chosen.contains(group),
              onTap: onToggle == null ? null : () => onToggle!(group),
            ),
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.note,
    required this.chosen,
    required this.onTap,
  });

  final String label;
  final String note;
  final bool chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = chosen ? scheme.onPrimary : scheme.onSurface;
    return Semantics(
      button: true,
      checked: chosen,
      child: Material(
        color: chosen ? scheme.primary : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: chosen ? scheme.primary : scheme.outline,
            width: 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (chosen) ...[
                        Icon(Icons.check_rounded, size: 15, color: ink),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                  // Never two lines on a narrow phone
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      note,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                        color: chosen ? ink : scheme.onSurfaceVariant,
                      ),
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

/// "Which age groups do you have?" under a ticked Juvenile card: on
/// registration step 1 and in "Add Juvenile". The red line shows as long as
/// nothing is chosen.
class AgeGroupQuestion extends StatelessWidget {
  const AgeGroupQuestion({
    super.key,
    required this.chosen,
    required this.onToggle,
    this.notes = const {},
  });

  final Iterable<AgeGroup> chosen;
  final ValueChanged<AgeGroup>? onToggle;
  final Map<AgeGroup, String> notes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(height: 25, thickness: 1, color: scheme.outline),
        const Text(
          'Which age groups do you have?',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        Text(
          'Tick every one you will enter, at least one',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 9),
        AgeGroupChips(chosen: chosen, onToggle: onToggle, notes: notes),
        if (chosen.isEmpty) const AgeGroupProblem(noAgeGroupText),
      ],
    );
  }
}

/// The small red line under the three boxes.
class AgeGroupProblem extends StatelessWidget {
  const AgeGroupProblem(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: Theme.of(context).colorScheme.error,
      ),
    ),
  );
}
