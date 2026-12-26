import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';

/// "A tap opens the exact place" (HT): when [on], the page scrolls to
/// [child] once it has opened, and a gold ring shows it for a moment (two
/// soft pulses). With less motion it jumps there and the ring stands still.
class Spotlight extends StatefulWidget {
  const Spotlight({super.key, required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  State<Spotlight> createState() => _SpotlightState();
}

class _SpotlightState extends State<Spotlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _ring = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    // After the page has slid in
    if (widget.on) _wait = Timer(const Duration(milliseconds: 400), _show);
  }

  void _show() {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.12,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 450),
      curve: Curves.easeInOutCubic,
    );
    _ring.forward(from: 0);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.on) return widget.child;
    final calm = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _ring,
      child: widget.child,
      builder: (context, child) {
        final t = _ring.value;
        // 0 → full → half → full → 0
        final strength = t == 0 || t == 1
            ? 0.0
            : calm
            ? 1.0
            : math.min(1, math.sin(t * math.pi) * 2) *
                  (0.75 + 0.25 * math.cos(t * 4 * math.pi));
        return Container(
          key: const ValueKey('spotlight'),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.ghanaGold.withValues(
                alpha: strength.clamp(0, 1).toDouble(),
              ),
              width: 4,
              strokeAlign: BorderSide.strokeAlignOutside,
            ),
          ),
          child: child,
        );
      },
    );
  }
}
