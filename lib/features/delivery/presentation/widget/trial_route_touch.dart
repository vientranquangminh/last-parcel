import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/delivery_trial.dart';
import '../../data/model/road_graph.dart';
import 'trials_dialog.dart';

/// A finger follows roads. The engine receives only adjacent road endpoints.
class TrialRouteTouch extends StatefulWidget {
  const TrialRouteTouch({
    super.key,
    required this.run,
    required this.project,
    required this.labelFor,
    required this.onNext,
    required this.child,
  });

  final TrialRun run;
  final Offset Function(TrialPoint) project;
  final String Function(String node) labelFor;
  final ValueChanged<List<String>> onNext;
  final Widget child;

  @override
  State<TrialRouteTouch> createState() => _TrialRouteTouchState();
}

class _TrialRouteTouchState extends State<TrialRouteTouch> {
  String? _previousInDrag;
  TrialRun get run => widget.run;

  Offset _point(String node) => widget.project(run.level.points[node]!);

  RoadEdge? _snap(
    Offset finger,
    String from, {
    required bool tap,
    String? skip,
  }) {
    RoadEdge? closest;
    var bestDistance = double.infinity;
    for (final road in run.level.graph.edges) {
      if (road.from != from || road.to == skip) continue;
      final start = _point(road.from);
      final end = _point(road.to);
      final direction = end - start;
      final length = direction.distance;
      if (length == 0) continue;
      final delta = finger - start;
      final progress =
          (delta.dx * direction.dx + delta.dy * direction.dy) /
          direction.distanceSquared;
      if (progress < (tap ? .30 : .72)) continue;
      final distance =
          (finger - (start + direction * progress.clamp(0, 1))).distance;
      final tolerance = tap ? 27.0 : (length * .24).clamp(19.0, 26.0);
      if (distance <= tolerance && distance < bestDistance) {
        closest = road;
        bestDistance = distance;
      }
    }
    return closest;
  }

  void _drag(Offset start, Offset end) {
    if (run.nextDrawingRoads.isEmpty) return;
    var from = run.drawingEnd;
    var previous = _previousInDrag;
    final destinations = <String>[];
    final samples = math.max(1, ((end - start).distance / 10).ceil());
    for (var i = 1; i <= samples; i++) {
      final point = Offset.lerp(start, end, i / samples)!;
      final road = _snap(point, from, tap: false, skip: previous);
      if (road == null) continue;
      destinations.add(road.to);
      previous = from;
      from = road.to;
    }
    if (destinations.isEmpty) return;
    widget.onNext(destinations);
    _previousInDrag = previous;
  }

  @override
  Widget build(BuildContext context) {
    final end = _point(run.drawingEnd);
    final goal = run.nextDrawingStop;
    return GestureDetector(
      key: const ValueKey('trial-draw-gesture'),
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: (details) {
        if (run.nextDrawingRoads.isEmpty) return;
        final road = _snap(details.localPosition, run.drawingEnd, tap: true);
        if (road != null) widget.onNext([road.to]);
      },
      onPanStart: (_) => _previousInDrag = null,
      onPanUpdate: (details) =>
          _drag(details.localPosition - details.delta, details.localPosition),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (goal != null && goal.id != run.drawingEnd)
            _ring(_point(goal.id), TrialsColors.gold, 26),
          _ring(end, TrialsColors.ink, 25, filled: true),
          for (final road in run.nextDrawingRoads) _roadButton(context, road),
        ],
      ),
    );
  }

  Widget _ring(Offset point, Color color, double size, {bool filled = false}) =>
      Positioned(
        left: point.dx - size / 2,
        top: point.dy - size / 2,
        width: size,
        height: size,
        child: IgnorePointer(
          key: filled ? const ValueKey('trial-draw-end') : null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? color : null,
              border: Border.all(
                color: filled ? TrialsColors.goldLight : color,
                width: 3,
              ),
            ),
            child: filled
                ? const Icon(Icons.circle, color: TrialsColors.cream, size: 8)
                : null,
          ),
        ),
      );

  Widget _roadButton(BuildContext context, RoadEdge road) {
    final point = _point(road.to);
    final strings = context.localization;
    final closed = run.level.isBlocked(road, run.now);
    final color = closed
        ? TrialsColors.coralDeep
        : road.isRough
        ? const Color(0xff876244)
        : TrialsColors.tealDeep;
    final label = widget.labelFor(road.to);
    final tooltip = closed
        ? strings.trialDrawClosedRoad(label)
        : road.isRough
        ? strings.trialDrawRoughRoad(label)
        : label;
    return Positioned(
      left: point.dx - 22,
      top: point.dy - 22,
      width: 44,
      height: 44,
      child: IconButton(
        key: ValueKey('trial-draw-node-${road.to}'),
        tooltip: tooltip,
        onPressed: () => widget.onNext([road.to]),
        padding: EdgeInsets.zero,
        icon: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: TrialsColors.cream, width: 2),
            boxShadow: const [
              BoxShadow(
                color: TrialsColors.shadow,
                blurRadius: 3,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: SizedBox(
            width: 22,
            height: 22,
            child: Icon(
              closed ? Icons.access_time_rounded : Icons.add_rounded,
              size: 13,
              color: TrialsColors.cream,
            ),
          ),
        ),
      ),
    );
  }
}
