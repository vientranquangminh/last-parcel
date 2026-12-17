import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/career.dart';
import '../../data/model/delivery_trial.dart';
import 'career_motion.dart';
import 'career_story.dart';
import 'career_widgets.dart';
import 'trials_dialog.dart';

/// One stop on the road: what the level list knows about a level.
typedef RoadStop = ({
  int number,
  int stars,
  bool medal,
  bool unlocked,
  TrialHazardKind? faced,
});

/// A stage's levels as stops along a winding road through its scenery.
class CareerRoad extends StatefulWidget {
  const CareerRoad({
    super.key,
    required this.stage,
    required this.stageName,
    required this.stops,
    required this.current,
    required this.currentTitle,
    required this.age,
    required this.vehicle,
    required this.onOpen,
  });

  final CareerStage stage;
  final String stageName;
  final List<RoadStop> stops;
  final int current;
  final String currentTitle;
  final int age;
  final TrialVehicle vehicle;
  final ValueChanged<int> onOpen;

  @override
  State<CareerRoad> createState() => _CareerRoadState();
}

class _CareerRoadState extends State<CareerRoad> {
  static const _step = 100.0;
  static const _lead = 150.0;
  static const _tail = 120.0;
  final _controllers = <String, ScrollController>{};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Where each stop sits on the road for a viewport of [size].
  List<Offset> _points(Size size, bool across) {
    final count = widget.stops.length;
    final cross = across ? size.height : size.width;
    final swing = across
        ? (cross / 2 - 62).clamp(0.0, 70.0)
        : (cross / 2 - 70).clamp(0.0, 120.0);
    return [
      for (var i = 0; i < count; i++)
        across
            ? Offset(
                _lead + i * _step,
                cross / 2 + 6 + swing * math.sin(i * .9),
              )
            : Offset(cross / 2 + swing * math.sin(i * .9), _lead + i * _step),
    ];
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final across = box.maxWidth >= box.maxHeight * .9;
      final view = Size(box.maxWidth, box.maxHeight);
      final points = _points(view, across);
      final length = _lead + (points.length - 1) * _step + _tail;
      final currentIndex = widget.stops.indexWhere(
        (stop) => stop.number == widget.current,
      );
      final currentPoint = currentIndex < 0 ? null : points[currentIndex];
      final focus = currentPoint == null
          ? 0.0
          : (across ? currentPoint.dx : currentPoint.dy);
      final markerHeight = 60 + MediaQuery.textScalerOf(context).scale(15);
      final markerAbove =
          across &&
          currentPoint != null &&
          currentPoint.dy >= markerHeight + 43;
      final markerBelow =
          across &&
          currentPoint != null &&
          !markerAbove &&
          view.height - currentPoint.dy >= markerHeight + 44;
      final viewLength = across ? view.width : view.height;
      final controller = _controllers.putIfAbsent(
        '${widget.stage.name}-$across',
        () => ScrollController(
          initialScrollOffset: (focus - viewLength / 2).clamp(
            0.0,
            math.max(0.0, length - viewLength),
          ),
        ),
      );
      final canvas = across
          ? Size(math.max(length, view.width), view.height)
          : Size(view.width, math.max(length, view.height));
      final motion = careerMotion(context);
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SingleChildScrollView(
          key: PageStorageKey('career-road-${widget.stage.name}'),
          controller: controller,
          scrollDirection: across ? Axis.horizontal : Axis.vertical,
          child: SizedBox.fromSize(
            size: canvas,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    key: const ValueKey('career-road'),
                    painter: _RoadPainter(
                      points: points,
                      across: across,
                      stage: widget.stage,
                      done: currentIndex < 0 ? points.length - 1 : currentIndex,
                    ),
                  ),
                ),
                Positioned(
                  left: across ? 14 : 0,
                  right: across ? null : 0,
                  top: across ? 14 : 20,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: PopIn(
                      child: _StageSign(
                        name: widget.stageName,
                        first: widget.stops.first.number,
                        last: widget.stops.last.number,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: across ? points.last.dx + 54 : points.last.dx - 18,
                  top: across ? points.last.dy - 70 : points.last.dy + 44,
                  child: const _FinishFlag(),
                ),
                for (final (index, stop) in widget.stops.indexed)
                  Positioned(
                    left: points[index].dx - 40,
                    top: points[index].dy - 40,
                    width: 80,
                    height: 80,
                    child: PopIn(
                      index: motion ? (index - currentIndex).abs() % 10 : 0,
                      child: _Stop(
                        stop: stop,
                        current: stop.number == widget.current,
                        onPressed: stop.unlocked
                            ? () => widget.onOpen(stop.number)
                            : null,
                      ),
                    ),
                  ),
                if (currentPoint != null)
                  Positioned(
                    left: across
                        ? currentPoint.dx -
                              (markerAbove || markerBelow ? 90 : 44)
                        : (currentPoint.dx < view.width / 2
                                  ? currentPoint.dx + 40
                                  : currentPoint.dx - 220)
                              .clamp(4.0, math.max(4.0, view.width - 184)),
                    top: !across
                        ? currentPoint.dy - 60
                        : markerAbove
                        ? currentPoint.dy - markerHeight - 40
                        : markerBelow
                        ? currentPoint.dy + 42
                        : (currentPoint.dy - markerHeight / 2).clamp(
                            4.0,
                            math.max(4.0, view.height - markerHeight),
                          ),
                    width: 180,
                    child: IgnorePointer(
                      child: PopIn(
                        index: 3,
                        from: const Offset(0, -.4),
                        child: _HereMarker(
                          key: const ValueKey('career-current-marker'),
                          title: widget.currentTitle,
                          age: widget.age,
                          vehicle: widget.vehicle,
                          below: markerBelow,
                          showPointer: !across || markerAbove || markerBelow,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.stop,
    required this.current,
    required this.onPressed,
  });

  final RoadStop stop;
  final bool current;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final done = stop.stars > 0;
    final (face, edge) = !stop.unlocked
        ? (TrialsColors.socket, TrialsColors.socketDeep)
        : current
        ? (TrialsColors.gold, TrialsColors.goldDeep)
        : stop.faced != null
        ? (TrialsColors.coral, TrialsColors.coralDeep)
        : done
        ? (TrialsColors.mint, TrialsColors.tealDeep)
        : (TrialsColors.cream, TrialsColors.slabEdge);
    final size = current ? 64.0 : 54.0;
    return Semantics(
      button: true,
      label: strings.trialLevel(stop.number),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size + 6,
            child: ChunkyTile(
              key: ValueKey('trial-level-${stop.number}'),
              radius: size / 2,
              depth: 6,
              face: face,
              edge: edge,
              padding: EdgeInsets.zero,
              onPressed: onPressed,
              child: Center(
                child: stop.unlocked
                    ? Text(
                        '${stop.number}',
                        style: TextStyle(
                          color: stop.faced != null && !current
                              ? TrialsColors.cream
                              : TrialsColors.ink,
                          fontSize: current ? 24 : 20,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    : Tooltip(
                        message: strings.trialLocked,
                        child: const Icon(
                          Icons.lock_rounded,
                          color: TrialsColors.socketDeep,
                          size: 22,
                        ),
                      ),
              ),
            ),
          ),
          if (stop.unlocked && (done || stop.medal))
            Positioned(
              bottom: current ? -4 : 0,
              child: IgnorePointer(
                child: _StarPill(stars: stop.stars, medal: stop.medal),
              ),
            ),
          if (stop.faced case final kind?)
            Positioned(
              top: current ? 0 : 4,
              right: current ? 0 : 6,
              child: Tooltip(
                message: strings.careerDisasterLevel,
                child: Container(
                  key: ValueKey('trial-disaster-${stop.number}'),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: TrialsColors.creamLight,
                    shape: BoxShape.circle,
                    border: Border.all(color: TrialsColors.coralDeep, width: 2),
                  ),
                  child: Icon(
                    hazardIcon(kind),
                    size: 14,
                    color: TrialsColors.coralDeep,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StarPill extends StatelessWidget {
  const _StarPill({required this.stars, required this.medal});

  final int stars;
  final bool medal;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.localization.trialStars(stars),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: TrialsColors.ink,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: TrialsColors.creamLight, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              Icons.star_rounded,
              size: 13,
              color: i < stars ? TrialsColors.starGold : TrialsColors.inkSoft,
            ),
          if (medal)
            const Icon(
              Icons.bolt_rounded,
              key: ValueKey('trial-medal'),
              size: 13,
              color: TrialsColors.goldLight,
            ),
        ],
      ),
    ),
  );
}

class _HereMarker extends StatelessWidget {
  const _HereMarker({
    super.key,
    required this.title,
    required this.age,
    required this.vehicle,
    required this.below,
    required this.showPointer,
  });

  final String title;
  final int age;
  final TrialVehicle vehicle;
  final bool below;
  final bool showPointer;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (below)
        RotatedBox(
          quarterTurns: 2,
          child: CustomPaint(size: const Size(14, 8), painter: _Pointer()),
        ),
      Raised(
        face: TrialsColors.creamLight,
        edge: TrialsColors.slabEdge,
        radius: 12,
        depth: 3,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: TrialsColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      const SizedBox(height: 3),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Raised(
            face: TrialsColors.mint,
            edge: TrialsColors.tealDeep,
            radius: 20,
            depth: 3,
            padding: const EdgeInsets.all(2),
            child: CareerPortrait(
              speaker: StorySpeaker.john,
              age: age,
              size: 30,
            ),
          ),
          const SizedBox(width: 3),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              color: TrialsColors.ink,
              shape: BoxShape.circle,
            ),
            child: Icon(
              vehicleIcon(vehicle),
              size: 16,
              color: TrialsColors.goldLight,
            ),
          ),
        ],
      ),
      if (showPointer && !below)
        CustomPaint(size: const Size(14, 8), painter: _Pointer()),
    ],
  );
}

class _Pointer extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close(),
      Paint()..color = TrialsColors.tealDeep,
    );
  }

  @override
  bool shouldRepaint(_Pointer oldDelegate) => false;
}

class _StageSign extends StatelessWidget {
  const _StageSign({
    required this.name,
    required this.first,
    required this.last,
  });

  final String name;
  final int first;
  final int last;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Raised(
        face: TrialsColors.goldLight,
        edge: TrialsColors.goldShade,
        radius: 12,
        depth: 4,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              style: const TextStyle(
                color: TrialsColors.ink,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              context.localization.careerRoadLevels(first, last),
              style: const TextStyle(
                color: TrialsColors.goldShade,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      Container(width: 6, height: 16, color: TrialsColors.trunk),
    ],
  );
}

class _FinishFlag extends StatelessWidget {
  const _FinishFlag();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox(
      width: 44,
      height: 64,
      child: CustomPaint(painter: _FlagPainter()),
    ),
  );
}

class _FlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4, 4, 4, size.height - 4),
        const Radius.circular(2),
      ),
      Paint()..color = TrialsColors.trunk,
    );
    final flag = Path()
      ..moveTo(8, 6)
      ..quadraticBezierTo(24, 0, 40, 8)
      ..lineTo(40, 28)
      ..quadraticBezierTo(24, 20, 8, 26)
      ..close();
    canvas.drawPath(flag, Paint()..color = TrialsColors.coral);
    final checks = Paint()..color = TrialsColors.creamLight;
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(
        Rect.fromLTWH(10 + i * 8, 9 + (i.isEven ? 0 : 7), 6, 6),
        checks,
      );
    }
    canvas.drawOval(
      Rect.fromLTWH(0, size.height - 6, 14, 6),
      Paint()..color = TrialsColors.shadow,
    );
  }

  @override
  bool shouldRepaint(_FlagPainter oldDelegate) => false;
}

class _Palette {
  const _Palette(this.ground, this.groundDeep, this.leaf, this.leafDeep);

  final Color ground;
  final Color groundDeep;
  final Color leaf;
  final Color leafDeep;
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.points,
    required this.across,
    required this.stage,
    required this.done,
  });

  final List<Offset> points;
  final bool across;
  final CareerStage stage;
  final int done;

  static const _palettes = {
    CareerStage.courier: _Palette(
      TrialsColors.grass,
      TrialsColors.grassDeep,
      TrialsColors.leaf,
      TrialsColors.leafDeep,
    ),
    CareerStage.shop: _Palette(
      TrialsColors.sand,
      TrialsColors.goldLight,
      TrialsColors.leaf,
      TrialsColors.leafDeep,
    ),
    CareerStage.carrier: _Palette(
      TrialsColors.mint,
      TrialsColors.mintLight,
      TrialsColors.tealDeep,
      TrialsColors.seaDeep,
    ),
    CareerStage.crisis: _Palette(
      TrialsColors.dusk,
      TrialsColors.duskDeep,
      TrialsColors.storm,
      TrialsColors.hud,
    ),
    CareerStage.company: _Palette(
      TrialsColors.goldLight,
      TrialsColors.sand,
      TrialsColors.coral,
      TrialsColors.coralDeep,
    ),
  };

  Path _road() {
    final path = Path();
    if (points.isEmpty) return path;
    final start = across
        ? Offset(0, points.first.dy)
        : Offset(points.first.dx, 0);
    final all = [start, ...points];
    path.moveTo(start.dx, start.dy);
    for (var i = 1; i < all.length; i++) {
      final a = all[i - 1];
      final b = all[i];
      final mid = across
          ? Offset((a.dx + b.dx) / 2, a.dy)
          : Offset(a.dx, (a.dy + b.dy) / 2);
      final mid2 = across
          ? Offset((a.dx + b.dx) / 2, b.dy)
          : Offset(b.dx, (a.dy + b.dy) / 2);
      path.cubicTo(mid.dx, mid.dy, mid2.dx, mid2.dy, b.dx, b.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final palette = _palettes[stage]!;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [
          palette.groundDeep,
          palette.ground,
        ]),
    );
    final random = math.Random(stage.index * 97 + 13);
    for (var i = 0; i < size.width * size.height / 9000; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      canvas.drawOval(
        Rect.fromCenter(center: at, width: 26, height: 10),
        Paint()..color = palette.groundDeep.withValues(alpha: .35),
      );
    }
    if (stage == CareerStage.carrier) _water(canvas, size);
    final road = _road();
    if (points.isNotEmpty) _scenery(canvas, size, palette, random);
    canvas
      ..drawPath(
        road.shift(const Offset(0, 6)),
        Paint()
          ..color = TrialsColors.shadow
          ..style = PaintingStyle.stroke
          ..strokeWidth = 34
          ..strokeCap = StrokeCap.round,
      )
      ..drawPath(
        road,
        Paint()
          ..color = TrialsColors.roadEdge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 34
          ..strokeCap = StrokeCap.round,
      )
      ..drawPath(
        road,
        Paint()
          ..color = TrialsColors.road
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..strokeCap = StrokeCap.round,
      );
    final doneAt = done < 0 || points.isEmpty
        ? 0.0
        : (across ? points[done].dx : points[done].dy);
    for (final metric in road.computeMetrics()) {
      for (var d = 6.0; d < metric.length; d += 22) {
        final segment = metric.extractPath(d, math.min(d + 11, metric.length));
        final at = metric.getTangentForOffset(d)!.position;
        final passed = (across ? at.dx : at.dy) <= doneAt;
        canvas.drawPath(
          segment,
          Paint()
            ..color = passed ? TrialsColors.gold : TrialsColors.lane
            ..style = PaintingStyle.stroke
            ..strokeWidth = passed ? 4 : 3
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void _water(Canvas canvas, Size size) {
    final band = across
        ? Rect.fromLTWH(0, size.height - 34, size.width, 34)
        : Rect.fromLTWH(size.width - 34, 0, 34, size.height);
    canvas.drawRect(band, Paint()..color = TrialsColors.sea);
    final wave = Paint()
      ..color = TrialsColors.mintLight.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final length = across ? size.width : size.height;
    for (var d = 10.0; d < length; d += 46) {
      final at = across
          ? Offset(d, size.height - 18)
          : Offset(size.width - 18, d);
      canvas.drawArc(
        Rect.fromCenter(center: at, width: 18, height: 8),
        math.pi,
        math.pi,
        false,
        wave,
      );
    }
  }

  void _scenery(
    Canvas canvas,
    Size size,
    _Palette palette,
    math.Random random,
  ) {
    final roadPoints = <Offset>[...points];
    bool clear(Offset at, double room) =>
        roadPoints.every((point) => (point - at).distance > room) &&
        at.dx > 10 &&
        at.dy > 10 &&
        at.dx < size.width - 10 &&
        at.dy < size.height - 10;
    final count = (size.width * size.height / 7000).round();
    final placed = <Offset>[];
    for (var i = 0; i < count * 3 && placed.length < count; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      if (!clear(at, 66) || placed.any((p) => (p - at).distance < 40)) {
        continue;
      }
      placed.add(at);
    }
    placed.sort((a, b) => a.dy.compareTo(b.dy));
    for (final (index, at) in placed.indexed) {
      switch (index % 5) {
        case 0 || 3:
          _tree(canvas, at, palette, 0.8 + random.nextDouble() * .5);
        case 1:
          _house(canvas, at, index);
        case 2:
          _bush(canvas, at, palette);
        default:
          _parcel(canvas, at);
      }
    }
  }

  void _tree(Canvas canvas, Offset at, _Palette palette, double scale) {
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: at + Offset(0, 14 * scale),
          width: 30 * scale,
          height: 9 * scale,
        ),
        Paint()..color = TrialsColors.shadow.withValues(alpha: .25),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: at + Offset(0, 6 * scale),
            width: 6 * scale,
            height: 16 * scale,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = TrialsColors.trunk,
      )
      ..drawCircle(
        at + Offset(0, -6 * scale),
        14 * scale,
        Paint()..color = palette.leafDeep,
      )
      ..drawCircle(
        at + Offset(-2 * scale, -9 * scale),
        11 * scale,
        Paint()..color = palette.leaf,
      )
      ..drawCircle(
        at + Offset(-6 * scale, -13 * scale),
        4 * scale,
        Paint()..color = TrialsColors.highlight.withValues(alpha: .35),
      );
  }

  void _bush(Canvas canvas, Offset at, _Palette palette) {
    for (final (dx, r) in [(-8.0, 7.0), (0.0, 9.0), (8.0, 7.0)]) {
      canvas.drawCircle(at + Offset(dx, 0), r, Paint()..color = palette.leaf);
    }
    canvas.drawCircle(
      at + const Offset(-2, -4),
      3,
      Paint()..color = TrialsColors.highlight.withValues(alpha: .3),
    );
  }

  void _house(Canvas canvas, Offset at, int index) {
    const walls = [
      TrialsColors.creamLight,
      TrialsColors.mintLight,
      TrialsColors.goldLight,
    ];
    const roofs = [
      TrialsColors.coral,
      TrialsColors.brick,
      TrialsColors.tealDeep,
    ];
    final body = Rect.fromCenter(center: at, width: 30, height: 22);
    canvas
      ..drawRect(
        body.shift(const Offset(3, 4)),
        Paint()..color = TrialsColors.shadow.withValues(alpha: .25),
      )
      ..drawRect(body, Paint()..color = walls[index % walls.length])
      ..drawPath(
        Path()
          ..moveTo(body.left - 4, body.top)
          ..lineTo(body.center.dx, body.top - 14)
          ..lineTo(body.right + 4, body.top)
          ..close(),
        Paint()..color = roofs[index % roofs.length],
      )
      ..drawRect(
        Rect.fromLTWH(body.center.dx - 4, body.bottom - 11, 8, 11),
        Paint()..color = TrialsColors.trunk,
      )
      ..drawRect(
        Rect.fromLTWH(body.left + 3, body.top + 4, 6, 6),
        Paint()..color = TrialsColors.skyTop,
      );
  }

  void _parcel(Canvas canvas, Offset at) {
    final box = Rect.fromCenter(center: at, width: 16, height: 13);
    canvas
      ..drawRect(
        box.shift(const Offset(2, 3)),
        Paint()..color = TrialsColors.shadow.withValues(alpha: .25),
      )
      ..drawRect(box, Paint()..color = TrialsColors.goldDeep)
      ..drawRect(
        Rect.fromLTWH(box.center.dx - 2, box.top, 4, box.height),
        Paint()..color = TrialsColors.goldLight,
      );
  }

  @override
  bool shouldRepaint(_RoadPainter oldDelegate) =>
      oldDelegate.stage != stage ||
      oldDelegate.done != done ||
      oldDelegate.across != across ||
      oldDelegate.points.length != points.length ||
      (points.isNotEmpty && oldDelegate.points.last != points.last);
}
