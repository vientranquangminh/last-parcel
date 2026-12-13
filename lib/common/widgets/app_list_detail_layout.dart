import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../resources/app_params.dart';
import '../resources/window_size.dart';
import 'app_content_width.dart';

/// Shows [list] alone at a readable width on narrow windows, and [list] beside [detail] on expanded ones.
class AppListDetailLayout extends StatefulWidget {
  const AppListDetailLayout({
    super.key,
    required this.list,
    required this.detail,
    required this.placeholder,
  });

  final Widget list;
  final Widget? detail;
  final Widget placeholder;

  /// Whether the window this context is shown in has room for the detail pane.
  static bool showsDetail(BuildContext context) =>
      context.windowSizeClass.isExpanded;

  @override
  State<AppListDetailLayout> createState() => _AppListDetailLayoutState();
}

class _AppListDetailLayoutState extends State<AppListDetailLayout> {
  final _listKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final list = KeyedSubtree(key: _listKey, child: widget.list);
    if (!AppListDetailLayout.showsDetail(context)) {
      return AppContentWidth(child: list);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: AppParams.listPaneWidth.w, child: list),
        const VerticalDivider(),
        Expanded(child: widget.detail ?? widget.placeholder),
      ],
    );
  }
}
