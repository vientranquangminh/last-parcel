import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/delivery_trial.dart';
import 'trials_dialog.dart';

/// The finger paints actual map coordinates. The model checks the road surface.
class TrialRouteTouch extends StatefulWidget {
  const TrialRouteTouch({
    super.key,
    required this.run,
    required this.project,
    required this.unproject,
    required this.onDrawTo,
    required this.child,
  });

  final TrialRun run;
  final Offset Function(TrialRoutePoint) project;
  final TrialRoutePoint Function(Offset) unproject;
  final bool Function(TrialRoutePoint) onDrawTo;
  final Widget child;

  @override
  State<TrialRouteTouch> createState() => _TrialRouteTouchState();
}

class _TrialRouteTouchState extends State<TrialRouteTouch> {
  int? _pointer;
  bool _offRoad = false;

  void _start(PointerDownEvent event) {
    final end = widget.project(widget.run.drawingEnd);
    final offset = event.localPosition - end;
    if (_pointer != null ||
        (event.buttons & kPrimaryButton) == 0 ||
        offset.distance > 34) {
      return;
    }
    widget.run.beginDrawingStroke();
    setState(() {
      _pointer = event.pointer;
      _offRoad = false;
    });
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final position = event.localPosition;
    final distance =
        (widget.project(widget.run.drawingEnd) - position).distance;
    if (_offRoad) {
      if (distance <= 12) setState(() => _offRoad = false);
      return;
    }
    if (distance < 1) return;
    if (!widget.onDrawTo(widget.unproject(position))) {
      setState(() => _offRoad = true);
    }
  }

  void _end(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerUpEvent && !_offRoad) {
      final position = event.localPosition;
      if ((widget.project(widget.run.drawingEnd) - position).distance >= 1) {
        widget.onDrawTo(widget.unproject(position));
      }
    }
    setState(() {
      _pointer = null;
      _offRoad = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final end = widget.project(widget.run.drawingEnd);
    return Listener(
      key: const ValueKey('trial-draw-gesture'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: _start,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          Positioned(
            left: end.dx - 13,
            top: end.dy - 13,
            width: 26,
            height: 26,
            child: IgnorePointer(
              key: const ValueKey('trial-draw-end'),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _offRoad
                      ? TrialsColors.coralDeep
                      : _pointer == null
                      ? TrialsColors.ink
                      : TrialsColors.goldDeep,
                  border: Border.all(color: TrialsColors.goldLight, width: 3),
                  boxShadow: const [
                    BoxShadow(color: TrialsColors.shadow, blurRadius: 3),
                  ],
                ),
                child: const Icon(
                  Icons.circle,
                  color: TrialsColors.cream,
                  size: 8,
                ),
              ),
            ),
          ),
          if (_offRoad)
            PositionedDirectional(
              bottom: 8,
              start: 8,
              end: 8,
              child: IgnorePointer(
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: TrialsColors.coralDeep,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Text(
                        context.localization.trialDrawStayOnRoad,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: TrialsColors.cream,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
