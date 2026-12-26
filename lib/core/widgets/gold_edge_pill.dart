import 'package:flutter/material.dart';

/// The pill behind the selected tab (HT1): the usual round pill, and its
/// lower edge is Ghana gold, so pill and gold are one shape. The theme gives
/// it to the bottom bar and to the laptop's side bar (`indicatorShape`).
class GoldEdgePill extends StadiumBorder {
  const GoldEdgePill({required this.gold});

  final Color gold;

  /// How thick the gold is in the middle. It gets thinner up the round ends.
  static const thickness = 3.0;

  /// The gold part of a pill as big as [rect]: the pill, less the same pill
  /// moved up by [thickness]. What is left is a thin smile along the bottom.
  Path goldEdge(Rect rect) => Path.combine(
    PathOperation.difference,
    getOuterPath(rect),
    getOuterPath(rect.translate(0, -thickness)),
  );

  /// Flutter fills the pill with its blue first, then calls this on top.
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    canvas.drawPath(goldEdge(rect), Paint()..color = gold);
  }

  @override
  bool operator ==(Object other) =>
      other is GoldEdgePill && other.gold == gold && other.side == side;

  @override
  int get hashCode => Object.hash(gold, side);
}
