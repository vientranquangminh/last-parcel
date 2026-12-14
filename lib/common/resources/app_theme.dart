import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../gen/colors.gen.dart';
import 'app_interaction_theme.dart';

/// Material and Cupertino themes of the app.
class AppTheme {
  AppTheme._();

  static const _seedColor = ColorName.blueSeljuk;

  /// Returns the colour scheme for [brightness].
  static ColorScheme colorScheme(Brightness brightness) =>
      ColorScheme.fromSeed(seedColor: _seedColor, brightness: brightness);

  /// Returns the Material theme for [brightness].
  static ThemeData materialTheme(Brightness brightness) =>
      AppInteractionTheme.apply(
        ThemeData(colorScheme: colorScheme(brightness)),
      );

  static ThemeData deliveryTheme(ThemeData base) {
    final colors = ColorScheme.fromSeed(seedColor: ColorName.greenGalapagos)
        .copyWith(
          primary: ColorName.greenGalapagos,
          onPrimary: ColorName.yellowVanillaShake,
          primaryContainer: ColorName.greenJadeMist,
          onPrimaryContainer: ColorName.cyanBayIslePointe,
          secondaryContainer: ColorName.orangeBee,
          onSecondaryContainer: ColorName.cyanBayIslePointe,
          surface: ColorName.yellowVanillaShake,
          surfaceContainerLow: ColorName.yellowVanillaShake,
          surfaceContainer: ColorName.orangeTideWhisper,
          surfaceContainerHigh: ColorName.greenBalmySeas,
          onSurface: ColorName.cyanBayIslePointe,
          onSurfaceVariant: ColorName.cyanIronCreek,
          inverseSurface: ColorName.cyanBayIslePointe,
          onInverseSurface: ColorName.yellowVanillaShake,
          outline: ColorName.cyanIronCreek,
          outlineVariant: ColorName.orangeSubtleSuede,
          error: ColorName.redThunderbird,
          errorContainer: ColorName.orangeWildMaple,
          onErrorContainer: ColorName.redThunderbird,
        );
    final theme = ThemeData(colorScheme: colors, platform: base.platform);
    return AppInteractionTheme.apply(
      theme.copyWith(
        scaffoldBackgroundColor: colors.surfaceContainer,
        textTheme: theme.textTheme.apply(fontFamily: 'Nunito City'),
      ),
    );
  }

  /// Returns the Cupertino theme for [brightness].
  static CupertinoThemeData cupertinoTheme(Brightness brightness) {
    final scheme = colorScheme(brightness);
    return CupertinoThemeData(
      brightness: brightness,
      primaryColor: scheme.primary,
      scaffoldBackgroundColor: scheme.surface,
    );
  }
}
