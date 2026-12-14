import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../resources/window_size.dart';

/// Locks phones to portrait and lets tablets and unfolded foldables turn freely, re-checking when the display changes.
class OrientationPolicy extends StatefulWidget {
  const OrientationPolicy({super.key, required this.child});

  final Widget child;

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

  static VoidCallback preferLandscape(BuildContext context) {
    final policy = context
        .getInheritedWidgetOfExactType<_OrientationScope>()
        ?.policy;
    policy?._setLandscape(true);
    return () => policy?._setLandscape(false);
  }

  @override
  State<OrientationPolicy> createState() => _OrientationPolicyState();
}

/// Tracks whether the current display is large and applies the matching orientations.
class _OrientationPolicyState extends State<OrientationPolicy>
    with WidgetsBindingObserver {
  bool? _large;
  bool _landscape = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _apply();
  }

  @override
  void didChangeMetrics() => _apply();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Sends the preferred orientations when the display's class has changed.
  void _apply() {
    if (!mounted) return;
    final large = View.of(context).display.isLargeScreen;
    if (large == _large) return;
    _large = large;
    _applyPreference();
  }

  void _setLandscape(bool landscape) {
    if (!mounted || landscape == _landscape) return;
    _landscape = landscape;
    _applyPreference();
  }

  void _applyPreference() {
    final large = _large;
    if (large == null) return;
    SystemChrome.setPreferredOrientations(
      OrientationPolicy.orientationsFor(large: large, landscape: _landscape),
    );
  }

  @override
  Widget build(BuildContext context) =>
      _OrientationScope(policy: this, child: widget.child);
}

class _OrientationScope extends InheritedWidget {
  const _OrientationScope({required this.policy, required super.child});

  final _OrientationPolicyState policy;

  @override
  bool updateShouldNotify(_OrientationScope oldWidget) => false;
}
