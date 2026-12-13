import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../extensions/platform_ext.dart';

/// Platform list row with a title, an optional subtitle and a tap action.
class AppPlatformListTile extends StatelessWidget {
  const AppPlatformListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Builds a Cupertino or Material list row.
  @override
  Widget build(BuildContext context) {
    if (context.isCupertino) {
      return CupertinoListTile(
        title: title,
        subtitle: subtitle,
        trailing:
            trailing ??
            (onTap == null ? null : const CupertinoListTileChevron()),
        onTap: onTap,
      );
    }
    return ListTile(
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
    );
  }
}
