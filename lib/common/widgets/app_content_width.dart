import 'package:flutter/widgets.dart';

import '../resources/window_size.dart';
import '../resources/app_params.dart';

/// Centres its content in a column no wider than [maxWidth] (`AppParams.maxContentWidth` by default), for tablets and unfolded foldables.
class AppContentWidth extends StatelessWidget {
  const AppContentWidth({
    super.key,
    required Widget this.child,
    this.maxWidth = AppParams.maxContentWidth,
  }) : builder = null;

  const AppContentWidth.builder({
    super.key,
    required Widget Function(BuildContext context, double inset) this.builder,
    this.maxWidth = AppParams.maxContentWidth,
  }) : child = null;

  final Widget? child;
  final double maxWidth;
  final Widget Function(BuildContext context, double inset)? builder;

  /// Builds the child inset to the column, or hands the inset to [builder] for scroll views.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final inset = constraints.hasBoundedWidth
          ? AppLayout.columnInset(constraints.maxWidth, maxWidth: maxWidth)
          : 0.0;
      final builder = this.builder;
      if (builder != null) return builder(context, inset);
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: child,
      );
    },
  );
}
