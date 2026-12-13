import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../resources/window_size.dart';

/// Locks phones to portrait and lets tablets and unfolded foldables turn freely, re-checking when the display changes.
class OrientationPolicy extends StatefulWidget {
  const OrientationPolicy({super.key, required this.child});

  final Widget child;

  /// Returns the orientations allowed on a large display or on a phone.
  static List<DeviceOrientation> orientationsFor({required bool large}) =>
      large ? const [] : const [DeviceOrientation.portraitUp];

  @override
  State<OrientationPolicy> createState() => _OrientationPolicyState();
}

/// Tracks whether the current display is large and applies the matching orientations.
class _OrientationPolicyState extends State<OrientationPolicy>
    with WidgetsBindingObserver {
  bool? _large;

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
    SystemChrome.setPreferredOrientations(
      OrientationPolicy.orientationsFor(large: large),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
