import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/widgets.dart';

import 'app_params.dart';

/// Material 3 window width classes the layouts adapt to.
enum WindowSizeClass {
  compact,
  medium,
  expanded;

  /// Returns the class of a window [width] logical pixels wide.
  static WindowSizeClass fromWidth(double width) {
    if (width >= AppParams.expandedMinWidth) return expanded;
    if (width >= AppParams.mediumMinWidth) return medium;
    return compact;
  }

  /// Whether this is the phone-size class.
  bool get isCompact => this == compact;

  /// Whether this class has room for a list and its detail side by side.
  bool get isExpanded => this == expanded;
}

/// Window size helpers for a screen or window size.
extension WindowSize on Size {
  /// Whether this is a tablet or unfolded foldable screen rather than a phone.
  bool get isLargeScreen => shortestSide >= AppParams.mediumMinWidth;

  /// Returns the width class of this size.
  WindowSizeClass get windowSizeClass => WindowSizeClass.fromWidth(width);

  /// Whether a window of this size shows a side rail instead of a bottom bar.
  bool get usesRail =>
      width >= AppParams.expandedMinWidth ||
      (width >= AppParams.mediumMinWidth && width > height);
}

/// Size helpers for the physical display, which split-screen windows don't change.
extension DisplaySize on Display {
  /// Whether this display belongs to a tablet or an unfolded foldable rather than a phone.
  bool get isLargeScreen => (size / devicePixelRatio).isLargeScreen;
}

/// Window size class of the current [MediaQuery].
extension WindowSizeContext on BuildContext {
  /// Returns the width class of the window this context is shown in.
  WindowSizeClass get windowSizeClass =>
      MediaQuery.sizeOf(this).windowSizeClass;
}

/// Layout maths shared by the adaptive widgets.
abstract final class AppLayout {
  /// Returns the side inset that centres a column at most [maxWidth] wide in [width].
  static double columnInset(
    double width, {
    double maxWidth = AppParams.maxContentWidth,
  }) => math.max(0, (width - maxWidth) / 2);
}
