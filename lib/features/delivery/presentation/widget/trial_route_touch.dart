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
    this.showDemo = false,
  });

  final TrialRun run;
  final Offset Function(TrialRoutePoint) project;
  final TrialRoutePoint Function(Offset) unproject;
  final bool Function(TrialRoutePoint) onDrawTo;
  final Widget child;
  final bool showDemo;

  @override
  State<TrialRouteTouch> createState() => _TrialRouteTouchState();
}

class _TrialRouteTouchState extends State<TrialRouteTouch> {
  int? _pointer;
  bool _offRoad = false;
  Offset _grab = Offset.zero;
  Offset _bias = Offset.zero;

  Offset _position(Offset finger) =>
      finger + _bias * (1 - ((finger - _grab).distance / 26).clamp(0.0, 1.0));

  void _start(PointerDownEvent event) {
    final end = widget.project(widget.run.drawingEnd);
    final offset = event.localPosition - end;
    if (_pointer != null ||
        (event.buttons & kPrimaryButton) == 0 ||
        offset.distance > 34) {
      return;
    }
    widget.run.beginDrawingStroke();
    _grab = event.localPosition;
    _bias = -offset;
    setState(() {
      _pointer = event.pointer;
      _offRoad = false;
    });
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final position = _position(event.localPosition);
    final distance =
        (widget.project(widget.run.drawingEnd) - position).distance;
    if (_offRoad) {
      if (distance <= 20) setState(() => _offRoad = false);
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
      final position = _position(event.localPosition);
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
          if (widget.showDemo && _pointer == null && widget.run.trail.isEmpty)
            IgnorePointer(
              child: _DrawingDemo(run: widget.run, project: widget.project),
            ),
          Positioned(
            left: end.dx - 16,
            top: end.dy - 16,
            width: 32,
            height: 32,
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

class _DrawingDemo extends StatelessWidget {
  const _DrawingDemo({required this.run, required this.project});

  final TrialRun run;
  final Offset Function(TrialRoutePoint) project;

  @override
  Widget build(BuildContext context) {
    final level = run.level;
    final parcel = level.parcels.first;
    final path = [
      project(level.points[trialDepot]!),
      for (final edge in level.path(trialDepot, parcel.id, 0, safe: true))
        project(level.points[edge.to]!),
    ];
    if (path.length < 2) return const SizedBox.shrink();
    final route = Path()..moveTo(path.first.dx, path.first.dy);
    for (final point in path.skip(1)) {
      route.lineTo(point.dx, point.dy);
    }
    final metric = route.computeMetrics().first;
    return TweenAnimationBuilder<double>(
      key: const ValueKey('trial-draw-demo'),
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1900),
      curve: Curves.easeInOut,
      builder: (context, progress, child) {
        final distance = metric.length * progress;
        final finger =
            metric.getTangentForOffset(distance)?.position ?? path.first;
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _PracticeLine(metric.extractPath(0, distance)),
              ),
            ),
            Positioned(
              left: finger.dx + 4,
              top: finger.dy + 4,
              child: const Icon(
                Icons.touch_app_rounded,
                color: TrialsColors.cream,
                size: 25,
                shadows: [Shadow(color: TrialsColors.ink, blurRadius: 4)],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PracticeLine extends CustomPainter {
  const _PracticeLine(this.path);

  final Path path;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = TrialsColors.gold.withValues(alpha: .66)
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PracticeLine oldDelegate) => oldDelegate.path != path;
}
