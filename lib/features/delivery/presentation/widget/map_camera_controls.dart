import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import 'trials_effects.dart';

/// Camera actions the map understands.
enum MapCameraCommand { zoomIn, zoomOut, rotate, reset }

/// A small stack of buttons that zoom, turn and reset the map.
class MapCameraControls extends StatelessWidget {
  const MapCameraControls({
    super.key,
    required this.onCommand,
    this.canRotate = true,
    this.horizontal = false,
  });

  final ValueChanged<MapCameraCommand> onCommand;
  final bool canRotate;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final colors = Theme.of(context).colorScheme;
    Widget button(MapCameraCommand command, IconData icon, String tooltip) =>
        AppPlatformIconButton(
          key: ValueKey('map-${command.name}'),
          icon: icon,
          size: 20,
          compact: true,
          color: colors.onSurface,
          tooltip: tooltip,
          onPressed: TrialSoundScope.tap(context, () => onCommand(command)),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(AppParams.radius12.r),
      ),
      child: Flex(
        direction: horizontal ? Axis.horizontal : Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        children: [
          button(MapCameraCommand.zoomIn, Icons.add_rounded, strings.mapZoomIn),
          button(
            MapCameraCommand.zoomOut,
            Icons.remove_rounded,
            strings.mapZoomOut,
          ),
          if (canRotate)
            button(
              MapCameraCommand.rotate,
              Icons.rotate_right_rounded,
              strings.mapRotate,
            ),
          button(
            MapCameraCommand.reset,
            Icons.center_focus_strong_rounded,
            strings.mapReset,
          ),
        ],
      ),
    );
  }
}
