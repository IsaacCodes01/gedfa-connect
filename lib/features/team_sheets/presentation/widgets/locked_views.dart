import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/player_checks/data/player_check_repository.dart';
import 'package:gedfa_connect/features/team_sheets/data/team_sheet_repository.dart';

/// MD-fix (Isaac, 22 Dec 2026): what a match's locked views read (both
/// sheets, the officials, the players check) is fetched again: after Try
/// again, and just after the lock.
void relistenMatch(WidgetRef ref, Fixture f) {
  ref
    ..invalidate(teamSheetProvider((f.id, f.home.id)))
    ..invalidate(teamSheetProvider((f.id, f.away.id)))
    ..invalidate(matchOfficialsProvider(f.id))
    ..invalidate(playerChecksProvider(f.id));
}

/// MD-fix (B): a screen that shows things which open at the lock listens
/// again a little after it, by itself: call [relistenAtLock] in `build`.
/// At [Fixture.lockedViewsAt] (+ a few seconds) the match's sheets,
/// officials and check are fetched afresh and the screen is drawn again,
/// so nothing refused a moment too early stays refused.
mixin RelistenAtLock<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Timer? _lockTimer;
  DateTime? _lockTimerAt;

  static const _after = Duration(seconds: 3);

  void relistenAtLock(Fixture? f) {
    final at = f?.lockedViewsAt?.add(_after);
    if (f == null || at == null || at == _lockTimerAt) return;
    _lockTimer?.cancel();
    _lockTimerAt = at;
    final wait = at.difference(DateTime.now());
    if (wait.isNegative || wait > const Duration(days: 1)) return;
    _lockTimer = Timer(wait, () {
      if (!mounted) return;
      relistenMatch(ref, f);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    super.dispose();
  }
}

/// MD-fix (B): instead of "No sheet saved" when the app could not read
/// something (no internet, or not allowed yet): say so, with Try again.
class LoadProblemLine extends StatelessWidget {
  const LoadProblemLine({
    super.key,
    required this.title,
    required this.onRetry,
    this.leading,
    this.detail = message,
  });

  final String title;

  /// The grey line: what may be wrong.
  final String detail;
  final Widget? leading;
  final VoidCallback onRetry;

  static const message =
      "Couldn't open it. Check the internet, then try again.";

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          leading ?? const Icon(Icons.error_outline, color: AppColors.ghanaRed),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onRetry,
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
            child: const OneLine(Text('Try again')),
          ),
        ],
      ),
    );
  }
}
