import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'app_params.dart';

/// Keyboard focus rings and mouse hover colours shared by the app themes.
abstract final class AppInteractionTheme {
  /// Returns [theme] with a high-contrast ring on focused buttons and visible focus and hover fills.
  static ThemeData apply(ThemeData theme) {
    final scheme = theme.colorScheme;
    final style = ButtonStyle(
      side: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.focused) ? focusRing(scheme) : null,
      ),
    );
    return theme.copyWith(
      focusColor: scheme.primaryContainer,
      hoverColor: scheme.surfaceContainerHighest,
      textButtonTheme: TextButtonThemeData(style: style),
      elevatedButtonTheme: ElevatedButtonThemeData(style: style),
      filledButtonTheme: FilledButtonThemeData(style: style),
      outlinedButtonTheme: OutlinedButtonThemeData(style: style),
      iconButtonTheme: IconButtonThemeData(style: style),
    );
  }

  /// Returns the border drawn around the control that has keyboard focus.
  static BorderSide focusRing(ColorScheme scheme) =>
      BorderSide(color: scheme.onSurface, width: AppParams.focusRingWidth.r);
}
