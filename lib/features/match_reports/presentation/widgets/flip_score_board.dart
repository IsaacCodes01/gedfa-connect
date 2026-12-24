import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/fixtures/domain/fixture.dart';
import 'package:gedfa_connect/features/fixtures/presentation/widgets/fixture_row.dart';

/// The colour a side plays in: its shirt, or the club's colour for a kit
/// made from photos (those have no colours of their own).
Color shirtColourOf(FixtureSide side, KitChoice choice) =>
    choice.kit.isPhotos ? side.colour : choice.kit.primary;

/// The scoreboard on top of the report (4a1): both crests, the score on
/// number cards that flip when a goal is added, a small line, and both
/// shirts' colours along the bottom.
class FlipScoreBoard extends StatelessWidget {
  const FlipScoreBoard({
    super.key,
    required this.fixture,
    required this.score,
    required this.line,
  });

  final Fixture fixture;
  final (int, int) score;
  final String line;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    // A very narrow phone (320) has room for the short names only
    final narrow = MediaQuery.sizeOf(context).width < 350;
    String nameOf(FixtureSide side) =>
        narrow && side.shortName.isNotEmpty ? side.shortName : side.name;
    Widget name(String text, TextAlign align) => Expanded(
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: align,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
    );

    return Semantics(
      container: true,
      label: '${f.home.name} ${score.$1}, ${f.away.name} ${score.$2}. $line',
      child: ExcludeSemantics(
        child: ColoredBox(
          color: AppColors.darkNavy,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    FixtureCrest(side: f.home, size: 36),
                    const SizedBox(width: 8),
                    name(nameOf(f.home), TextAlign.start),
                    const SizedBox(width: 8),
                    FlipNumber(value: score.$1),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 5),
                      child: Text(
                        ':',
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ),
                    FlipNumber(value: score.$2),
                    const SizedBox(width: 8),
                    name(nameOf(f.away), TextAlign.end),
                    const SizedBox(width: 8),
                    FixtureCrest(side: f.away, size: 36),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.boardSoft,
                    fontSize: 11.5,
                  ),
                ),
              ),
              SizedBox(
                height: 4,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ColoredBox(
                        color: shirtColourOf(f.home, f.kits.home),
                      ),
                    ),
                    Expanded(
                      child: ColoredBox(
                        color: shirtColourOf(f.away, f.kits.away),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One number on two half cards, like a stadium board (Isaac, 24 Dec
/// 2026): when [value] changes, the old top half falls and the new number
/// lands with a small bounce. With "reduce motion" on it just changes.
class FlipNumber extends StatefulWidget {
  const FlipNumber({super.key, required this.value});

  final int value;

  @override
  State<FlipNumber> createState() => _FlipNumberState();
}

class _FlipNumberState extends State<FlipNumber>
    with SingleTickerProviderStateMixin {
  static const _w = 40.0, _h = 52.0;

  late final AnimationController _flip;
  late final Animation<double> _fall;
  late final Animation<double> _land;
  late int _old = widget.value;

  @override
  void initState() {
    super.initState();
    _flip = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
      value: 1,
    );
    // A short wait first: the sheet the goal was added in is still closing
    _fall = CurvedAnimation(
      parent: _flip,
      curve: const Interval(0.18, 0.5, curve: Curves.easeInCubic),
    );
    _land = CurvedAnimation(
      parent: _flip,
      curve: const Interval(0.5, 1, curve: Curves.bounceOut),
    );
  }

  @override
  void didUpdateWidget(FlipNumber old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    _old = old.value;
    if (MediaQuery.disableAnimationsOf(context)) {
      _flip.value = 1;
    } else {
      _flip.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Container(
      width: _w,
      height: _h,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(6)),
        boxShadow: [
          BoxShadow(color: AppColors.flapShadow, offset: Offset(0, 3)),
        ],
      ),
      child: AnimatedBuilder(
        animation: _flip,
        builder: (context, _) {
          final moving = _flip.value < 1;
          final falling = moving && _fall.value < 1;
          return Stack(
            children: [
              _HalfCard(number: widget.value, top: true),
              _HalfCard(number: moving ? _old : widget.value, top: false),
              if (falling)
                _HalfCard(
                  number: _old,
                  top: true,
                  angle: -_fall.value * math.pi / 2,
                  shade: _fall.value * 0.5,
                )
              else if (moving)
                _HalfCard(
                  number: widget.value,
                  top: false,
                  angle: (1 - _land.value) * math.pi / 2,
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _HalfCard extends StatelessWidget {
  const _HalfCard({
    required this.number,
    required this.top,
    this.angle = 0,
    this.shade = 0,
  });

  final int number;
  final bool top;
  final double angle;
  final double shade;

  @override
  Widget build(BuildContext context) {
    const w = _FlipNumberState._w, h = _FlipNumberState._h;
    const r = Radius.circular(6);
    final side = top ? Alignment.topCenter : Alignment.bottomCenter;
    Widget half = SizedBox(
      width: w,
      height: h / 2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: top
              ? const BorderRadius.vertical(top: r)
              : const BorderRadius.vertical(bottom: r),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: top ? AppColors.flapTop : AppColors.flapBottom,
          ),
        ),
        child: ClipRect(
          child: Stack(
            children: [
              OverflowBox(
                alignment: side,
                minHeight: h,
                maxHeight: h,
                child: Center(
                  child: Text(
                    '$number',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: number > 9 ? 26 : 36,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ),
              // The light on the top edge and the fold in the middle
              Align(
                alignment: top ? Alignment.bottomCenter : Alignment.topCenter,
                child: Container(
                  height: top ? 1 : 0.5,
                  color: AppColors.flapShadow,
                ),
              ),
              if (top)
                const Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: 1,
                    width: w - 8,
                    child: ColoredBox(color: AppColors.flapEdge),
                  ),
                ),
              if (shade > 0)
                Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: shade),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (angle != 0) {
      half = Transform(
        alignment: top ? Alignment.bottomCenter : Alignment.topCenter,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.004)
          ..rotateX(angle),
        child: half,
      );
    }
    return Positioned(
      left: 0,
      top: top ? 0 : null,
      bottom: top ? null : 0,
      child: half,
    );
  }
}
