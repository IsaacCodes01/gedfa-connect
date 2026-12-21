import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';

/// Cards side by side that swipe one at a time, with dots under them
/// (MT-d, mockup MT4e: the season card and the Today card). They slide on
/// their own every [every]; a finger on them stops that until 3 s after it
/// lets go. The row is as tall as the tallest card.
class SwipeCards extends StatefulWidget {
  const SwipeCards({
    super.key,
    required this.children,
    this.every = const Duration(seconds: 3),
  });

  final List<Widget> children;
  final Duration every;

  @override
  State<SwipeCards> createState() => _SwipeCardsState();
}

class _SwipeCardsState extends State<SwipeCards> {
  final _scroll = ScrollController();
  Timer? _timer;
  int _page = 0;
  double _width = 0;

  /// A finger (or the mouse) is on the cards
  bool _held = false;
  DateTime _waitUntil = DateTime(0);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _timer = Timer.periodic(widget.every, (_) => _next());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_width <= 0) return;
    final page = (_scroll.offset / _width).round().clamp(
      0,
      widget.children.length - 1,
    );
    if (page != _page) setState(() => _page = page);
  }

  void _next() {
    if (!mounted || _held || DateTime.now().isBefore(_waitUntil)) return;
    if (!_scroll.hasClients || widget.children.length < 2) return;
    // Someone who asked for less motion swipes by hand
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _goTo((_page + 1) % widget.children.length);
  }

  void _goTo(int page) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      page * _width,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
    );
  }

  void _letGo() {
    _held = false;
    _waitUntil = DateTime.now().add(const Duration(seconds: 3));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final count = widget.children.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            _width = box.maxWidth;
            return Listener(
              onPointerDown: (_) => _held = true,
              onPointerUp: (_) => _letGo(),
              onPointerCancel: (_) => _letGo(),
              child: MouseRegion(
                onEnter: (_) => _held = true,
                onExit: (_) => _letGo(),
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  physics: const PageScrollPhysics(),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < count; i++)
                          SizedBox(
                            width: box.maxWidth,
                            // The card that isn't showing is quiet for
                            // screen readers
                            child: ExcludeSemantics(
                              excluding: i != _page,
                              child: widget.children[i],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              Semantics(
                button: true,
                selected: i == _page,
                label: 'Card ${i + 1} of $count',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _goTo(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 4,
                    ),
                    child: AnimatedContainer(
                      key: ValueKey('swipeDot$i'),
                      duration: const Duration(milliseconds: 250),
                      width: i == _page ? 20 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        color: i == _page
                            ? (dark ? AppColors.ghanaGold : AppColors.deepBlue)
                            : (dark
                                  ? AppColors.darkCardBorder
                                  : AppColors.border),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

/// The small green dot before "Today" that breathes (a soft ring grows
/// out of it every 1.6 s). Still when the phone asks for less motion.
class LiveDot extends StatefulWidget {
  const LiveDot({super.key});

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: 8,
        height: 8,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, _) {
            // The ring grows over the first 70 % and fades away
            final t = (_pulse.value / 0.7).clamp(0.0, 1.0);
            return DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.darkGreen,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.darkGreen.withValues(alpha: 0.5 * (1 - t)),
                    spreadRadius: 6 * t,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
