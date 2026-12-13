import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../extensions/platform_ext.dart';
import '../resources/app_params.dart';

/// A tappable panel with a coloured border.
class AppPlatformCard extends StatelessWidget {
  const AppPlatformCard({
    super.key,
    required this.child,
    this.onTap,
    this.borderColor,
    this.padding = AppParams.gutter12,
    this.borderWidth = AppParams.borderWidth2,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? borderColor;
  final double padding;
  final double borderWidth;

  /// Builds a Cupertino or Material tappable panel.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppParams.radius4.r);
    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? scheme.outline,
          width: borderWidth.r,
        ),
      ),
      child: Padding(padding: EdgeInsets.all(padding.r), child: child),
    );
    if (context.isCupertino) {
      return CupertinoButton(
        onPressed: onTap,
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        child: decorated,
      );
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: radius, child: decorated),
    );
  }
}
