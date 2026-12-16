import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/delivery_trial.dart';
import '../../data/model/road_graph.dart';
import 'trials_dialog.dart';

/// A finger follows roads. The engine receives only adjacent road endpoints.
class TrialRouteTouch extends StatelessWidget {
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
  final ValueChanged<String> onNext;
  final Widget child;

  Offset _point(String node) => project(run.level.points[node]!);

  void _snap(Offset finger, {required bool tap}) {
    RoadEdge? closest;
    var bestDistance = double.infinity;
    for (final road in run.nextDrawingRoads) {
      final start = _point(road.from);
      final end = _point(road.to);
      final direction = end - start;
      final length = direction.distance;
      if (length == 0) continue;
      final delta = finger - start;
      final progress =
          (delta.dx * direction.dx + delta.dy * direction.dy) /
          direction.distanceSquared;
      if (progress < (tap ? .52 : .68)) continue;
      final distance = tap
          ? (finger - end).distance
          : (finger - (start + direction * progress.clamp(0, 1))).distance;
      final tolerance = tap ? 34.0 : (length * .24).clamp(19.0, 30.0);
      if (distance <= tolerance && distance < bestDistance) {
        closest = road;
        bestDistance = distance;
      }
    }
    if (closest != null) onNext(closest.to);
  }

  @override
  Widget build(BuildContext context) {
    final end = _point(run.drawingEnd);
    final goal = run.unconnectedStops.firstOrNull ?? run.cargo.lastOrNull;
    return GestureDetector(
      key: const ValueKey('trial-draw-gesture'),
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: (details) => _snap(details.localPosition, tap: true),
      onPanStart: (details) => _snap(details.localPosition, tap: false),
      onPanUpdate: (details) {
        // Walk the finger's last movement in small steps so a fast swipe
        // can cross several intersections without skipping over a turn.
        final steps = math.max(1, (details.delta.distance / 10).ceil());
        final previous = details.localPosition - details.delta;
        for (var i = 1; i <= steps; i++) {
          _snap(previous + details.delta * (i / steps), tap: false);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          if (goal != null && !run.drawingComplete && goal.id != run.drawingEnd)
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
    final label = labelFor(road.to);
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
        onPressed: () => onNext(road.to),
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
