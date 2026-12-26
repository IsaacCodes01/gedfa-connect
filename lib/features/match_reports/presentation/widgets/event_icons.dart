import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/match_reports/domain/match_report.dart';

/// The drawn icons of a match (4a1, mockup 4a): not a font and not emoji,
/// so they look the same on every phone.
enum MatchGlyph {
  goal('Goal'),
  penalty('Penalty goal'),
  penaltyMissed('Penalty missed'),
  ownGoal('Own goal'),
  yellow('Yellow card'),
  red('Red card'),
  secondYellow('Second yellow card'),
  sub('Substitution'),
  injurySub('Injury substitution'),

  /// Beside a shirt: went off hurt (the red arrow of the two, and a plus).
  injuryOff('Went off injured'),
  assist('Assist');

  const MatchGlyph(this.label);

  final String label;

  static MatchGlyph of(MatchEvent e, {bool secondYellow = false}) =>
      switch (e.type) {
        MatchEventType.goal => switch (e.goal) {
          GoalKind.open || GoalKind.header || GoalKind.freeKick => goal,
          GoalKind.penalty => penalty,
          GoalKind.own => ownGoal,
        },
        MatchEventType.card =>
          e.card == CardColour.red
              ? red
              : secondYellow
              ? MatchGlyph.secondYellow
              : yellow,
        MatchEventType.sub => e.isInjury ? injurySub : sub,
        MatchEventType.miss => penaltyMissed,
      };
}

class MatchIcon extends StatelessWidget {
  const MatchIcon(this.glyph, {super.key, this.size = 22, this.color});

  final MatchGlyph glyph;
  final double size;

  /// The boot and the goal frame; the others keep their own colours.
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(
      glyph,
      color ?? Theme.of(context).colorScheme.onSurface,
    ),
  );
}

/// Draws on a 24 × 24 grid, scaled to the size asked for.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.ink);

  final MatchGlyph glyph;
  final Color ink;

  static Paint _fill(Color c) => Paint()..color = c;
  static Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24);
    switch (glyph) {
      case MatchGlyph.goal:
        _ball(canvas, Colors.white, AppColors.ink, AppColors.ink);
      case MatchGlyph.ownGoal:
        _ball(canvas, AppColors.cardRed, AppColors.cardRedLine, Colors.white);
      case MatchGlyph.penalty:
        _penalty(canvas);
      case MatchGlyph.penaltyMissed:
        _penalty(canvas, missed: true);
      case MatchGlyph.yellow:
        _tilted(canvas, AppColors.ghanaGold, AppColors.cardYellowLine);
      case MatchGlyph.red:
        _tilted(canvas, AppColors.cardRed, AppColors.cardRedLine);
      case MatchGlyph.secondYellow:
        _card(
          canvas,
          const Rect.fromLTWH(3, 2, 11, 17),
          AppColors.ghanaGold,
          AppColors.cardYellowLine,
        );
        _card(
          canvas,
          const Rect.fromLTWH(9, 5, 11, 17),
          AppColors.cardRed,
          Colors.white,
        );
      case MatchGlyph.sub:
        _sub(canvas);
      case MatchGlyph.injurySub:
        _sub(canvas);
        _plus(canvas, 3.5, 2.6);
      case MatchGlyph.injuryOff:
        // On a white disc: it shows on a shirt of any colour
        canvas.drawCircle(const Offset(12, 12), 12.5, _fill(Colors.white));
        _sub(canvas, on: false);
        _plus(canvas, 4.6, 3.2);
      case MatchGlyph.assist:
        _boot(canvas);
    }
    canvas.restore();
  }

  static void _card(Canvas canvas, Rect r, Color fill, Color line) {
    final shape = RRect.fromRectAndRadius(r, const Radius.circular(2));
    canvas
      ..drawRRect(shape, _fill(fill))
      ..drawRRect(shape, _line(line, 1.1));
  }

  static void _tilted(Canvas canvas, Color fill, Color line) {
    canvas
      ..save()
      ..translate(12, 12)
      ..rotate(7 * math.pi / 180);
    _card(canvas, const Rect.fromLTWH(-6, -9, 12, 18), fill, line);
    canvas.restore();
  }

  /// A football: the middle patch and five seams.
  static void _ball(Canvas canvas, Color skin, Color edge, Color patch) {
    const c = Offset(12, 12);
    Offset at(int i, double r) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      return c + Offset(math.cos(a), math.sin(a)) * r;
    }

    canvas.drawCircle(c, 10.2, _fill(skin));
    canvas.drawPath(
      Path()..addPolygon([for (var i = 0; i < 5; i++) at(i, 4.4)], true),
      _fill(patch),
    );
    for (var i = 0; i < 5; i++) {
      canvas.drawLine(at(i, 4.4), at(i, 9.4), _line(patch, 1.6));
    }
    canvas.drawCircle(c, 10.2, _line(edge, 1.7));
  }

  /// The goal frame and net with the ball in front; [missed]: a red cross
  /// where the ball would be.
  void _penalty(Canvas canvas, {bool missed = false}) {
    final net = _line(ink.withValues(alpha: 0.4), 0.8);
    for (final x in const [6.5, 10.2, 13.8, 17.5]) {
      canvas.drawLine(Offset(x, 4), Offset(x, 13), net);
    }
    for (final y in const [7.6, 11.2]) {
      canvas.drawLine(Offset(3, y), Offset(21, y), net);
    }
    canvas.drawPath(
      Path()..addPolygon(const [
        Offset(2.4, 20.5),
        Offset(2.4, 3.4),
        Offset(21.6, 3.4),
        Offset(21.6, 20.5),
      ], false),
      _line(ink, 2.2),
    );
    if (missed) {
      final cross = _line(AppColors.cardRed, 3);
      canvas
        ..drawLine(const Offset(7.8, 11.6), const Offset(16.2, 20), cross)
        ..drawLine(const Offset(16.2, 11.6), const Offset(7.8, 20), cross);
      return;
    }
    canvas
      ..save()
      ..translate(5.1, 8.9)
      ..scale(0.575);
    _ball(canvas, Colors.white, AppColors.ink, AppColors.ink);
    canvas.restore();
  }

  /// Two curved arrows in a circle: green on, red off.
  static void _sub(Canvas canvas, {bool on = true}) {
    const circle = Rect.fromLTWH(3.4, 3.4, 17.2, 17.2);
    void half(Color c, double turn) {
      canvas
        ..save()
        ..translate(12, 12)
        ..rotate(turn)
        ..translate(-12, -12);
      final p = _line(c, 2.6);
      canvas
        ..drawArc(circle, -173 * math.pi / 180, 133 * math.pi / 180, false, p)
        ..drawPath(
          Path()..addPolygon(const [
            Offset(19.4, 2.2),
            Offset(19.4, 6.8),
            Offset(14.8, 6.8),
          ], false),
          p,
        )
        ..restore();
    }

    if (on) half(AppColors.subOn, 0);
    half(AppColors.subOff, math.pi);
  }

  /// A red medical plus in the middle: an injury.
  static void _plus(Canvas canvas, double arm, double width) {
    final p = _line(AppColors.cardRed, width)..strokeCap = StrokeCap.butt;
    canvas
      ..drawLine(Offset(12 - arm, 12), Offset(12 + arm, 12), p)
      ..drawLine(Offset(12, 12 - arm), Offset(12, 12 + arm), p);
  }

  /// A slim boot, toe down (boot 1 of the mockup).
  void _boot(Canvas canvas) {
    final fill = _fill(ink);
    canvas
      ..saveLayer(const Rect.fromLTWH(-2, -2, 28, 28), Paint())
      ..translate(12, 12)
      ..rotate(24 * math.pi / 180)
      ..translate(-12, -12)
      ..drawPath(
        Path()
          ..moveTo(1.8, 8.9)
          ..relativeCubicTo(0, -1.2, 1, -1.6, 1.9, -1)
          ..relativeCubicTo(1.4, 0.9, 3.2, 0.9, 4.7, -0.2)
          ..relativeLineTo(1, -0.4)
          ..relativeCubicTo(2, 2.3, 4.9, 3.6, 8.4, 4.2)
          ..relativeCubicTo(2.8, 0.5, 4.6, 1.5, 4.6, 2.8)
          ..relativeCubicTo(0, 0.7, -0.6, 1.1, -1.5, 1.1)
          ..lineTo(3.9, 15.4)
          ..relativeCubicTo(-1.3, 0, -2.1, -0.8, -2.1, -2)
          ..close(),
        fill,
      );
    for (final x in const [4.4, 7.6, 15.2, 18.4]) {
      canvas.drawPath(
        Path()..addPolygon([
          Offset(x, 15.6),
          Offset(x + 1.8, 15.6),
          Offset(x + 1.4, 18.1),
          Offset(x + 0.5, 18.1),
        ], true),
        fill,
      );
    }
    // The laces are cut out, so they show whatever is behind the boot
    final cut = _line(Colors.white, 1)..blendMode = BlendMode.clear;
    canvas
      ..drawLine(const Offset(10.2, 10.4), const Offset(11.7, 9), cut)
      ..drawLine(const Offset(12.2, 11.6), const Offset(13.5, 10.2), cut)
      ..drawLine(const Offset(14.3, 12.4), const Offset(15.4, 11), cut)
      ..restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.ink != ink;
}

/// ↑ green (on) or ↓ red (off).
class OnOffArrow extends StatelessWidget {
  const OnOffArrow({super.key, required this.on, this.size = 14});

  final bool on;
  final double size;

  static Color colour(BuildContext context, {required bool on}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return on
        ? (dark ? AppColors.darkApprovedText : AppColors.greenInk)
        : Theme.of(context).colorScheme.error;
  }

  @override
  Widget build(BuildContext context) => Icon(
    on ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
    size: size,
    color: colour(context, on: on),
  );
}
