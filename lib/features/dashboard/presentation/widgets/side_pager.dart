import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/dashboard/presentation/widgets/dashboard_card.dart';

/// The pills over the match cards and Recent results (HT4): one is blue. A
/// gold dot on a pill = something is still to do there.
class HomePills extends StatefulWidget {
  const HomePills({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.dots = const {},
    this.dotMeaning = 'team sheet still to do',
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  /// The places with a gold dot.
  final Set<int> dots;

  /// What the dot says to a screen reader.
  final String dotMeaning;

  @override
  State<HomePills> createState() => _HomePillsState();
}

class _HomePillsState extends State<HomePills> {
  final _keys = <int, GlobalKey>{};

  @override
  void didUpdateWidget(HomePills old) {
    super.didUpdateWidget(old);
    if (widget.selected == old.selected) return;
    // A swipe can choose a pill that is off the screen: bring it in, only
    // sideways (never move the page)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _keys[widget.selected]?.currentContext;
      if (!mounted || at == null) return;
      Scrollable.of(at).position.ensureVisible(
        at.findRenderObject()!,
        alignment: 0.5,
        duration: dashboardMotion(context),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final (i, label) in widget.labels.indexed)
            Padding(
              key: _keys[i] ??= GlobalKey(),
              padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
              child: Semantics(
                button: true,
                selected: i == widget.selected,
                label: widget.dots.contains(i)
                    ? '$label, ${widget.dotMeaning}'
                    : label,
                excludeSemantics: true,
                child: Material(
                  color: i == widget.selected ? scheme.primary : scheme.surface,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: i == widget.selected
                          ? scheme.primary
                          : dashboardBorder(context),
                    ),
                  ),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => widget.onChanged(i),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 34),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: i == widget.selected
                                  ? scheme.onPrimary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                          if (widget.dots.contains(i)) ...[
                            const SizedBox(width: 6),
                            Container(
                              key: ValueKey('pillDot-$i'),
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.ghanaGold,
                                border: Border.all(
                                  color: AppColors.goldInk,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One page of a [SidePager].
typedef SidePage = ({String label, bool dot, Widget child});

/// A swipe page for each side of the club (HT4), with pills above and dots
/// under: a tap on a pill slides there. One page: no pills, no dots, no
/// swipe. On a phone the next card peeks in at the side.
class SidePager extends StatefulWidget {
  const SidePager({super.key, required this.pages});

  final List<SidePage> pages;

  @override
  State<SidePager> createState() => _SidePagerState();
}

class _SidePagerState extends State<SidePager> {
  static const _gap = 10.0;

  final _scroll = ScrollController();
  int _page = 0;

  /// From one card to the next, and how far a middle card stops before it
  double _step = 1;
  double _peek = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(SidePager old) {
    super.didUpdateWidget(old);
    if (_page >= widget.pages.length) _page = widget.pages.length - 1;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final page = ((_scroll.offset + _peek / 2) / _step).round().clamp(
      0,
      widget.pages.length - 1,
    );
    if (page != _page) setState(() => _page = page);
  }

  void _goTo(int page) {
    if (!_scroll.hasClients) return;
    final to = (page * _step - _peek / 2).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    final time = dashboardMotion(context);
    if (time == Duration.zero) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(to, duration: time, curve: Curves.easeInOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages;
    if (pages.length == 1) return pages.single.child;
    final phone = MediaQuery.sizeOf(context).width < 600;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HomePills(
          labels: [for (final p in pages) p.label],
          dots: {
            for (final (i, p) in pages.indexed)
              if (p.dot) i,
          },
          selected: _page,
          onChanged: _goTo,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            _peek = phone ? 26 : 0;
            final width = box.maxWidth - _peek;
            _step = width + _gap;
            return SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              // On a phone the cards run on to the edge of the screen
              clipBehavior: phone ? Clip.none : Clip.hardEdge,
              physics: _SnapPhysics(step: _step, peek: _peek),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, p) in pages.indexed) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      SizedBox(width: width, child: p.child),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < pages.length; i++)
                AnimatedContainer(
                  key: ValueKey('sideDot$i'),
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 20 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: i == _page
                        ? scheme.primary
                        : dashboardBorder(context),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Stops on a card: a swipe goes on to the next one, a small pull goes back.
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({required this.step, required this.peek, super.parent});

  final double step;
  final double peek;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(step: step, peek: peek, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final at = (position.pixels + peek / 2) / step;
    final page = velocity > tolerance.velocity
        ? at.ceil()
        : velocity < -tolerance.velocity
        ? at.floor()
        : at.round();
    final to = (page * step - peek / 2).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((to - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      to,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
