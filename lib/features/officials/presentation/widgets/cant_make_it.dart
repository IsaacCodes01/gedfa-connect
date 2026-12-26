import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';
import 'package:gedfa_connect/core/widgets/slide_up_sheet.dart';
import 'package:gedfa_connect/features/officials/data/officials_repository.dart';
import 'package:gedfa_connect/features/officials/domain/match_officials.dart';

/// "Can't make it" (3.5b), from Home and from Match details: asks why in a
/// sheet that slides up (BK2), then tells the FA.
Future<void> askCantMakeIt(
  BuildContext context,
  WidgetRef ref,
  Appointment a,
) async {
  final me = a.officials[a.place];
  if (me == null) return;
  // Read now: Home may show another card while the reason is typed, and it
  // must still be sent
  final officials = ref.read(officialsRepositoryProvider);
  final reason = await showTextSheet(
    context,
    icon: Icons.event_busy_rounded,
    tone: AccentTone.gold,
    title: "Can't make it?",
    label: 'Why? *',
    helper: 'The FA reads it and appoints someone else.',
    minLength: 3,
    action: 'Tell the FA',
  );
  if (reason == null) return;
  try {
    await officials.cantMakeIt(a.match, place: a.place, me: me, reason: reason);
    if (context.mounted) AppToast.success(context, 'The FA has been told.');
  } catch (error) {
    if (context.mounted) AppToast.error(context, appErrorMessage(error));
  }
}

/// HT2: "I can come after all" takes it back and tells the FA. While it
/// sends, a second tap does nothing.
class ComeAfterAllButton extends ConsumerStatefulWidget {
  const ComeAfterAllButton({super.key, required this.appointment});

  final Appointment appointment;

  @override
  ConsumerState<ComeAfterAllButton> createState() => _ComeAfterAllState();
}

class _ComeAfterAllState extends ConsumerState<ComeAfterAllButton> {
  bool _busy = false;

  Future<void> _send() async {
    final a = widget.appointment;
    final me = a.officials[a.place];
    if (me == null || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(officialsRepositoryProvider)
          .canComeAfterAll(a.match, place: a.place, me: me);
      if (mounted) AppToast.success(context, 'The FA knows you are coming.');
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.tonal(
    onPressed: _busy ? null : _send,
    child: OneLine(Text(_busy ? 'Telling the FA…' : 'I can come after all')),
  );
}
