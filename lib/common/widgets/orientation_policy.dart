import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../navigation/route_const.dart';
import '../resources/window_size.dart';

/// Locks phones to portrait and lets tablets and unfolded foldables turn freely, re-checking when the display changes.
class OrientationPolicy extends StatefulWidget {
  const OrientationPolicy({super.key, required this.child, this.router});

  final Widget child;
  final GoRouter? router;

  /// Returns the orientations allowed on a large display or on a phone.
  static List<DeviceOrientation> orientationsFor({
    required bool large,
    bool landscape = false,
  }) => large
      ? const []
      : landscape
      ? const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]
      : const [DeviceOrientation.portraitUp];

  @override
  State<OrientationPolicy> createState() => _OrientationPolicyState();
}

/// Tracks whether the current display is large and applies the matching orientations.
class _OrientationPolicyState extends State<OrientationPolicy>
    with WidgetsBindingObserver {
  bool? _large;
  bool? _landscape;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.router?.routerDelegate.addListener(_apply);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _apply();
  }

  @override
  void didUpdateWidget(OrientationPolicy oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router == widget.router) return;
    oldWidget.router?.routerDelegate.removeListener(_apply);
    widget.router?.routerDelegate.addListener(_apply);
    _apply();
  }

  @override
  void didChangeMetrics() => _apply();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.router?.routerDelegate.removeListener(_apply);
    super.dispose();
  }

  /// Sends the preferred orientations when the display's class has changed.
  void _apply() {
    if (!mounted) return;
    final large = View.of(context).display.isLargeScreen;
    final route = widget
        .router
        ?.routerDelegate
        .currentConfiguration
        .lastOrNull
        ?.route
        .name;
    final landscape =
        widget.router != null &&
        (route == null ||
            route == AppRouteName.splash ||
            route == AppRouteName.trials ||
            route == AppRouteName.cosmeticShop);
    if (large == _large && landscape == _landscape) return;
    _large = large;
    _landscape = landscape;
    SystemChrome.setPreferredOrientations(
      OrientationPolicy.orientationsFor(large: large, landscape: landscape),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
