import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';

/// What the online note says.
const liveNoteText = 'Live · updates by itself';

/// SO-a2 (Isaac, 21 Dec 2026): what the offline note says.
const savedCopyNoteText =
    "Showing what you saw last time. It updates when you're back online.";

/// The small line at the bottom of every Home (FA, team, referee). Online:
/// the numbers change by themselves. Offline (S3): what you see is the copy
/// the phone kept, and it will update when the internet comes back.
class LiveNote extends ConsumerWidget {
  const LiveNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(isOnlineProvider).value ?? true;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: Row(
          key: ValueKey(online),
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              online ? Icons.bolt_rounded : Icons.history_rounded,
              size: 15,
              color: muted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                online ? liveNoteText : savedCopyNoteText,
                maxLines: online ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
