import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_portal/flutter_portal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:overlay_support/overlay_support.dart';

import 'common/resources/app_language.dart';
import 'common/resources/app_theme.dart';
import 'common/widgets/app_keyboard_shortcuts.dart';
import 'common/widgets/app_screen_util_scope.dart';
import 'common/widgets/orientation_policy.dart';
import 'generated/l10n.dart';
import 'navigation/app_routes.dart';

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final locale =
        ref.watch(appLanguageProvider).asData?.value ??
        AppLanguage.defaultLocale;
    return OverlaySupport.global(
      child: _isCupertinoPlatform
          ? CupertinoApp.router(
              onGenerateTitle: (context) =>
                  AppLocalizations.of(context).deliveryTitle,
              localizationsDelegates: _localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: locale,
              debugShowCheckedModeBanner: false,
              builder: (context, child) =>
                  _buildRoot(context, child, router, cupertino: true),
              routerConfig: router,
            )
          : MaterialApp.router(
              onGenerateTitle: (context) =>
                  AppLocalizations.of(context).deliveryTitle,
              localizationsDelegates: _localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: locale,
              debugShowCheckedModeBanner: false,
              builder: (context, child) =>
                  _buildRoot(context, child, router, cupertino: false),
              routerConfig: router,
            ),
    );
  }

  static const _localizationsDelegates = [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// Whether the app runs as a Cupertino app (iOS and macOS).
  static bool get _isCupertinoPlatform => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => true,
    _ => false,
  };

  /// Wraps the routed page in orientation, screen scaling, shortcuts, portals and the app themes.
  Widget _buildRoot(
    BuildContext context,
    Widget? child,
    GoRouter router, {
    required bool cupertino,
  }) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    final page = child ?? Container();
    return OrientationPolicy(
      router: router,
      child: DisplayFeatureSubScreen(
        child: AppScreenUtilScope(
          child: AppKeyboardShortcuts(
            child: Portal(
              child: Theme(
                data: AppTheme.materialTheme(brightness),
                child: cupertino
                    ? CupertinoTheme(
                        data: AppTheme.cupertinoTheme(brightness),
                        child: page,
                      )
                    : page,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
