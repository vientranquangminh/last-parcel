import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../extensions/platform_ext.dart';
import '../resources/app_interaction_theme.dart';
import '../resources/app_params.dart';
import 'app_tap_target.dart';

/// Pill-shaped chip that can be selected, tapped or removed.
class AppPlatformChip extends StatelessWidget {
  const AppPlatformChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.onDeleted,
    this.deleteTooltip,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onDeleted;
  final String? deleteTooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final foreground = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurfaceVariant;
    final labelStyle = textTheme.labelLarge?.copyWith(color: foreground);
    if (!context.isCupertino) {
      return onDeleted != null && onTap == null
          ? InputChip(
              label: Text(label),
              labelStyle: labelStyle,
              selected: selected,
              onDeleted: onDeleted,
              onPressed: onDeleted,
              showCheckmark: false,
              deleteButtonTooltipMessage: deleteTooltip,
              deleteIconColor: foreground,
              visualDensity: VisualDensity.compact,
            )
          : FilterChip(
              label: Text(label),
              labelStyle: labelStyle,
              selected: selected,
              showCheckmark: false,
              onSelected: onTap == null ? null : (_) => onTap!(),
              selectedColor: scheme.secondaryContainer,
              visualDensity: VisualDensity.compact,
            );
    }
    return AppTapTarget(
      onTap: onTap ?? onDeleted,
      builder: (context, focused, hovered) => Container(
        padding: AppParams.badgePadding.r,
        decoration: BoxDecoration(
          color: selected
              ? scheme.secondaryContainer
              : hovered
              ? scheme.surfaceContainerHighest
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppParams.radius24.r),
          border: focused
              ? Border.fromBorderSide(AppInteractionTheme.focusRing(scheme))
              : Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: labelStyle),
            if (onDeleted != null) ...[
              SizedBox(width: 4.w),
              Icon(Icons.close, size: 14.r, color: foreground),
            ],
          ],
        ),
      ),
    );
  }
}
