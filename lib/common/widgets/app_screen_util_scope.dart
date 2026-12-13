import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../resources/app_screen_util.dart';

/// Starts ScreenUtil for the window size and rebuilds [child] when that size changes.
class AppScreenUtilScope extends StatefulWidget {
  const AppScreenUtilScope({super.key, required this.child});

  final Widget child;

  @override
  State<AppScreenUtilScope> createState() => _AppScreenUtilScopeState();
}

class _AppScreenUtilScopeState extends State<AppScreenUtilScope> {
  Size? _size;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (size.isEmpty || size == _size) return;
    ScreenUtil.init(
      context,
      designSize: AppScreenUtil.designSizeFor(size),
      splitScreenMode: AppScreenUtil.splitScreenModeFor(size),
      minTextAdapt: true,
    );
    if (_size != null) (context as Element).visitChildren(_markNeedsBuild);
    _size = size;
  }

  @override
  Widget build(BuildContext context) {
    if (_size == null) return const SizedBox.shrink();
    return widget.child;
  }

  /// Marks [element] and everything below it to build again with the new scale.
  void _markNeedsBuild(Element element) {
    element
      ..markNeedsBuild()
      ..visitChildren(_markNeedsBuild);
  }
}
