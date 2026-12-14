import 'package:flutter/widgets.dart';

/// Shared unscaled sizes and timings used across the app's widgets.
class AppParams {
  AppParams._();

  static const radius4 = 4.0;
  static const radius12 = 12.0;
  static const radius18 = 18.0;
  static const radius24 = 24.0;

  static const gutter12 = 12.0;
  static const gutter24 = 24.0;
  static const borderWidth2 = 2.0;

  static const buttonHeight = 48.0;
  static const pillPadding = EdgeInsets.symmetric(horizontal: 14, vertical: 8);
  static const badgePadding = EdgeInsets.symmetric(horizontal: 8, vertical: 2);
  static const compactSegmentPadding = 6.0;

  static const mediumMinWidth = 600.0;
  static const expandedMinWidth = 840.0;
  static const largeScreenMaxScale = 1.2;
  static const maxContentWidth = 600.0;
  static const listPaneWidth = 360.0;
  static const navRailWidth = 80.0;
  static const navRailItemSpacing = 12.0;
  static const navIconSize = 24.0;

  static const focusRingWidth = 3.0;

  static const countUpDuration = Duration(milliseconds: 900);
  static const starPopDuration = Duration(milliseconds: 1100);
  static const splashDuration = Duration(milliseconds: 2600);
  static const reactionPop = Duration(milliseconds: 700);
}
