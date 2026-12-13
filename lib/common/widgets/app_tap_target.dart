import 'package:flutter/widgets.dart';

/// Builds a widget that responds to taps, to Enter and Space while it has keyboard focus, and to mouse hover.
class AppTapTarget extends StatefulWidget {
  const AppTapTarget({super.key, required this.onTap, required this.builder});

  final VoidCallback? onTap;

  /// Builds the content, told whether it shows keyboard focus and whether a mouse hovers over it.
  final Widget Function(BuildContext context, bool focused, bool hovered)
  builder;

  @override
  State<AppTapTarget> createState() => _AppTapTargetState();
}

class _AppTapTargetState extends State<AppTapTarget> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    return FocusableActionDetector(
      enabled: onTap != null,
      mouseCursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            onTap?.call();
            return null;
          },
        ),
      },
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      onShowHoverHighlight: (value) => setState(() => _hovered = value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: widget.builder(
          context,
          _focused && onTap != null,
          _hovered && onTap != null,
        ),
      ),
    );
  }
}
