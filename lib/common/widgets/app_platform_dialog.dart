import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../extensions/platform_ext.dart';
import '../resources/app_params.dart';

/// Shows [child] in a dismissible Material or Cupertino dialog.
Future<void> showAppPlatformDialog(
  BuildContext context, {
  required Widget child,
}) {
  final scheme = Theme.of(context).colorScheme;
  if (context.isCupertino) {
    return showCupertinoDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => Center(
        child: Container(
          constraints: BoxConstraints(maxWidth: AppParams.maxContentWidth.w),
          padding: EdgeInsets.all(AppParams.gutter24.r),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(AppParams.radius4.r),
              border: Border.all(
                color: scheme.outline,
                width: AppParams.borderWidth2.r,
              ),
            ),
            child: DefaultTextStyle(
              style: CupertinoTheme.of(dialogContext).textTheme.textStyle,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppParams.radius4.r),
        side: BorderSide(
          color: scheme.outline,
          width: AppParams.borderWidth2.r,
        ),
      ),
      child: child,
    ),
  );
}
