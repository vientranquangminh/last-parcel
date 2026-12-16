import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/model/delivery_trial.dart';
import '../../data/model/road_graph.dart';
import 'trials_dialog.dart';

/// Extends a connected route from its handle as the player traces the roads.
class TrialRouteTouch extends StatefulWidget {
  const TrialRouteTouch({
    super.key,
    required this.run,
    required this.project,
    required this.onNext,
    required this.child,
  });

  final TrialRun run;
  final Offset Function(TrialPoint) project;
  final ValueChanged<List<String>> onNext;
  final Widget child;

  @override
  State<TrialRouteTouch> createState() => _TrialRouteTouchState();
}

class _TrialRouteTouchState extends State<TrialRouteTouch> {
  int? _pointer;
  Offset? _preview;

  Offset _point(String node) => widget.project(widget.run.level.points[node]!);

  ({RoadEdge road, Offset tip, bool reached})? _follow(
    String from,
    Offset finger,
    Offset movement,
  ) {
    ({RoadEdge road, Offset tip, bool reached})? best;
    var bestDistance = double.infinity;
    final start = _point(from);
    for (final road in widget.run.level.graph.edges) {
      if (road.from != from) continue;
      final direction = _point(road.to) - start;
      final length = direction.distance;
      if (length == 0) continue;
      final progress =
          _dot(finger - start, direction) / direction.distanceSquared;
      if (progress <= 0) continue;
      final tip = start + direction * progress.clamp(0, 1);
      final distance = (finger - tip).distance;
      if (distance > (length * .26).clamp(17.0, 29.0)) continue;
      final alignment = _dot(movement, direction) / length / movement.distance;
      // Prefer the road under the stroke. Its direction breaks ties at joints.
      final score = distance - math.max(0.0, alignment) * 6;
      if (score >= bestDistance) continue;
      bestDistance = score;
      best = (
        road: road,
        tip: tip,
        reached: alignment > 0 && progress >= 1 - math.min(.16, 18 / length),
      );
    }
    return best;
  }

  double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  void _start(PointerDownEvent event) {
    final run = widget.run;
    if (_pointer != null ||
        (event.buttons & kPrimaryButton) == 0 ||
        run.drawingComplete ||
        (_point(run.drawingEnd) - event.localPosition).distance > 30) {
      return;
    }
    setState(() => _pointer = event.pointer);
  }

  void _move(PointerMoveEvent event) {
    final run = widget.run;
    if (event.pointer != _pointer ||
        run.drawingComplete ||
        event.delta == Offset.zero) {
      return;
    }
    final end = event.localPosition;
    final movement = event.localDelta;
    if (movement == Offset.zero) return;
    final start = end - movement;
    final samples = math.max(1, (movement.distance / 6).ceil());
    final destinations = <String>[];
    var from = run.drawingEnd;
    Offset? preview;
    for (var i = 1; i <= samples; i++) {
      final finger = Offset.lerp(start, end, i / samples)!;
      final match = _follow(from, finger, movement);
      if (match != null && match.reached) {
        destinations.add(match.road.to);
        from = match.road.to;
        preview = null;
      } else {
        preview = match?.tip;
      }
    }
    if (destinations.isNotEmpty) widget.onNext(destinations);
    setState(() => _preview = run.drawingComplete ? null : preview);
  }

  void _end(PointerEvent event) {
    if (event.pointer != _pointer) return;
    setState(() {
      _pointer = null;
      _preview = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final end = _point(run.drawingEnd);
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
          if (_preview case final tip?)
            IgnorePointer(
              child: CustomPaint(
                key: const ValueKey('trial-draw-ink'),
                painter: _LiveStroke(end, tip),
              ),
            ),
          Positioned(
            left: end.dx - 14,
            top: end.dy - 14,
            width: 28,
            height: 28,
            child: IgnorePointer(
              key: const ValueKey('trial-draw-end'),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _pointer == null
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
        ],
      ),
    );
  }
}

class _LiveStroke extends CustomPainter {
  const _LiveStroke(this.start, this.tip);

  final Offset start;
  final Offset tip;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(
        start,
        tip,
        paint
          ..color = TrialsColors.ink
          ..strokeWidth = 9,
      )
      ..drawLine(
        start,
        tip,
        paint
          ..color = TrialsColors.goldLight
          ..strokeWidth = 5,
      );
  }

  @override
  bool shouldRepaint(_LiveStroke oldDelegate) =>
      oldDelegate.start != start || oldDelegate.tip != tip;
}
