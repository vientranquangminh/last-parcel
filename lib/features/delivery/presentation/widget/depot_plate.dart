import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/resources/app_params.dart';

class DepotPlate extends StatelessWidget {
  const DepotPlate({
    super.key,
    required this.child,
    required this.face,
    required this.edge,
    this.padding = EdgeInsets.zero,
    this.radius = AppParams.radius18,
    this.depth = 5,
  });

  final Widget child;
  final Color face;
  final Color edge;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double depth;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius.r);
    final stroke = 2.r;
    return Container(
      margin: EdgeInsets.only(bottom: depth.r),
      padding: EdgeInsets.all(stroke),
      decoration: BoxDecoration(
        color: face,
        borderRadius: corners,
        border: Border.all(color: edge, width: stroke),
        boxShadow: [BoxShadow(color: edge, offset: Offset(0, depth.r))],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular((radius - 2).r),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.surface.withValues(alpha: .16),
              Colors.transparent,
            ],
            stops: const [0, .65],
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
