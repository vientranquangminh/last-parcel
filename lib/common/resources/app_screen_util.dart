import 'dart:math';

import 'package:flutter/widgets.dart';

import 'app_config.dart';
import 'app_params.dart';

/// Picks the flutter_screenutil design size for a screen.
abstract final class AppScreenUtil {
  /// Returns the design turned to match [screen], grown so sizes scale by at most [AppParams.largeScreenMaxScale].
  static Size designSizeFor(Size screen) {
    final base = screen.width > screen.height
        ? AppConfiguration.mainAppSize.flipped
        : AppConfiguration.mainAppSize;
    return Size(
      max(base.width, screen.width / AppParams.largeScreenMaxScale),
      max(base.height, screen.height / AppParams.largeScreenMaxScale),
    );
  }

  /// Whether flutter_screenutil should use split-screen mode on [screen].
  static bool splitScreenModeFor(Size screen) => screen.width <= screen.height;
}
