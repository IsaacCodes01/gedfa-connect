import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/domain/team_home.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/match_card_parts.dart';
import 'package:gedfa_connect/features/team_sheets/domain/sheet_status.dart';

/// The team sheet on the Next match card (3.1c; one box since HT4): gold
/// "not started" with Make it; green "saved" (a tap shows the sheet); grey
/// "locked" (the same); red when the lock passed with nothing saved.
class SheetLine extends StatelessWidget {
  const SheetLine({
    super.key,
    required this.status,
    required this.now,
    required this.onOpen,
    required this.onView,
  });

  final SheetStatus status;
  final DateTime now;

  /// Make the sheet (step 1).
  final VoidCallback onOpen;

  /// The sheet as saved (the Check step); it can be changed from there.
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final due = status.due == null ? '' : dueWords(status.due!, now);
    return switch (status.state) {
      SheetState.notStarted => StateStrip(
        icon: Icons.assignment_rounded,
        tone: AccentTone.gold,
        title: 'Team sheet: not started',
        detail: 'Due $due',
        trailing: FilledButton(
          style: smallButton(context),
          onPressed: onOpen,
          child: const Text(
            'Make it',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      SheetState.saved => StateStrip(
        icon: Icons.task_alt_rounded,
        tone: AccentTone.green,
        title: 'Team sheet saved · ${status.sheet!.playerCount} players',
        detail: 'You can change it until $due',
        onTap: onView,
      ),
      SheetState.locked => StateStrip(
        icon: Icons.lock_rounded,
        tone: AccentTone.grey,
        title: 'Team sheet locked · ${status.sheet!.playerCount} players',
        detail: 'It can no longer be changed',
        onTap: onView,
      ),
      SheetState.missed => const StateStrip(
        icon: Icons.error_rounded,
        tone: AccentTone.red,
        title: 'No team sheet',
        detail: 'It locked with nothing saved',
      ),
    };
  }
}
