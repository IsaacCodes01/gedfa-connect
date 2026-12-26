import 'package:flutter/material.dart';

/// Scrolls the page inside [page] smoothly back to its top (HT1: a tap on
/// the tab you are already on). With less motion it jumps there.
///
/// It looks for the page's own up-and-down scroll views, so the screens need
/// no extra code. Rows that swipe sideways stay where they are.
void scrollToTop(BuildContext page) {
  final calm = MediaQuery.disableAnimationsOf(page);

  void visit(Element element) {
    if (element is StatefulElement && element.state is ScrollableState) {
      final scrollable = element.state as ScrollableState;
      if (axisDirectionToAxis(scrollable.axisDirection) == Axis.vertical) {
        final position = scrollable.position;
        if (position.hasContentDimensions &&
            position.pixels > position.minScrollExtent) {
          if (calm) {
            position.jumpTo(position.minScrollExtent);
          } else {
            position.animateTo(
              position.minScrollExtent,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeInOutCubic,
            );
          }
        }
        // This is the page's list: nothing inside it needs moving
        return;
      }
    }
    element.visitChildElements(visit);
  }

  page.visitChildElements(visit);
}
