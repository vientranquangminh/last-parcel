import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../extensions/platform_ext.dart';
import '../resources/app_params.dart';

/// Shows [builder]'s content in a bottom sheet with rounded top corners.
Future<T?> showAppModalSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final scheme = Theme.of(context).colorScheme;
  final radius = BorderRadius.vertical(
    top: Radius.circular(AppParams.radius18.r),
  );
  if (context.isCupertino) {
    return showCupertinoModalPopup<T>(
      context: context,
      builder: (context) => Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppParams.maxContentWidth.w),
          child: Material(
            color: scheme.surfaceContainerLow,
            borderRadius: radius,
            child: SafeArea(child: builder(context)),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: scheme.surfaceContainerLow,
    isScrollControlled: true,
    useSafeArea: true,
    shape: RoundedRectangleBorder(borderRadius: radius),
    constraints: BoxConstraints(maxWidth: AppParams.maxContentWidth.w),
    builder: (context) => SafeArea(child: builder(context)),
  );
}
