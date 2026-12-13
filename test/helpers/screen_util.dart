import 'package:flutter/widgets.dart';
import 'package:flutter_template/common/widgets/app_screen_util_scope.dart';

/// App builder that starts ScreenUtil the way the app does.
Widget screenUtilBuilder(BuildContext context, Widget? child) =>
    AppScreenUtilScope(child: child ?? const SizedBox.shrink());
