import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../extensions/platform_ext.dart';
import '../resources/app_params.dart';

/// Single-choice segmented control styled for the current platform.
class AppPlatformSegmentedControl<T extends Object> extends StatelessWidget {
  const AppPlatformSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Whether segments use tight padding so short labels fit narrow rows.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (context.isCupertino) {
      return CupertinoSlidingSegmentedControl<T>(
        groupValue: selected,
        children: {
          for (final MapEntry(:key, :value) in segments.entries)
            key: Text(value),
        },
        onValueChanged: (value) {
          if (value != null) onChanged(value);
        },
      );
    }
    return SegmentedButton<T>(
      segments: [
        for (final MapEntry(:key, :value) in segments.entries)
          ButtonSegment(value: key, label: Text(value)),
      ],
      selected: {selected},
      showSelectedIcon: false,
      style: compact
          ? SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.symmetric(
                horizontal: AppParams.compactSegmentPadding.w,
              ),
            )
          : null,
      onSelectionChanged: (values) => onChanged(values.single),
    );
  }
}
