import 'dart:ui';
import 'package:flutter/material.dart';

/// Global high-smoothness scroll behavior for the Metro launcher UI.
///
/// Applies elastic, normal-deceleration [BouncingScrollPhysics] across all
/// scrollables, enables multi-device pointer dragging, and removes the
/// platform overscroll glow/stretch shader pass for maximum frame-pacing
/// smoothness on high-refresh-rate displays.
class MetroScrollBehavior extends MaterialScrollBehavior {
  const MetroScrollBehavior();

  /// Highest-smoothness bouncing scroll physics with natural deceleration.
  static const ScrollPhysics smoothPhysics = BouncingScrollPhysics(
    decelerationRate: ScrollDecelerationRate.normal,
    parent: AlwaysScrollableScrollPhysics(),
  );

  /// Default cache extent (in logical pixels) for virtualized lists/grids.
  static const double defaultCacheExtent = 900.0;

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => smoothPhysics;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
