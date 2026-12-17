import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/delivery_trial.dart';
import '../../data/model/road_graph.dart';
import '../../data/repository/cosmetic_store.dart';
import 'godot_city_view.dart';
import 'trial_route_touch.dart';

String trialPlaceName(BuildContext context, TrialPlace place) {
  final strings = context.localization;
  return switch (place) {
    TrialPlace.bakery => strings.trialPlaceBakery,
    TrialPlace.market => strings.trialPlaceMarket,
    TrialPlace.florist => strings.trialPlaceFlorist,
    TrialPlace.clinic => strings.placeClinic,
    TrialPlace.factory => strings.factoryStop,
    TrialPlace.pier => strings.trialPlacePier,
  };
}

class TrialMap extends StatelessWidget {
  const TrialMap({
    super.key,
    required this.run,
    required this.onSelect,
    this.planning = false,
    this.look = CourierLook.standard,
    this.onDrawTo,
    this.showDrawDemo = false,
  });

  final TrialRun run;
  final ValueChanged<TrialParcel> onSelect;
  final bool planning;
  final CourierLook look;
  final bool Function(TrialRoutePoint)? onDrawTo;
  final bool showDrawDemo;

  @override
  Widget build(BuildContext context) {
    final fallback = _FlatTrialMap(
      run: run,
      onSelect: onSelect,
      showLegend: planning && !run.level.supportsDrawing,
      onDrawTo: planning ? onDrawTo : null,
      showDrawDemo: showDrawDemo,
    );
    return GodotCityView(
      scene: GodotCityView.supported ? _scene(context) : '',
      fallback: fallback,
      progress: run.active == null ? null : run.edgeProgress,
      canRotate: false,
      preferFlat: planning,
      onSelect: (id) {
        for (final parcel in run.level.parcels) {
          if (parcel.id == id) onSelect(parcel);
        }
      },
    );
  }

  String _scene(BuildContext context) {
    final level = run.level;
    final strings = context.localization;
    final cargo = run.cargo;
    final gate = level.gate;
    final streets = level.graph.edges.where(
      (edge) => edge.from.compareTo(edge.to) < 0,
    );
    final parcels = {for (final parcel in level.parcels) parcel.id: parcel};
    String roadLabel(RoadEdge edge) {
      if (level.passes.where((pass) => pass.matches(edge)).firstOrNull
          case final fare?) {
        return strings.trialPassCoins(fare.coins);
      }
      if (gate?.matches(edge) == true) {
        return level.gateIsBridge ? strings.trialBridge : strings.roadwork;
      }
      if (level.closures.any((closure) => closure.matches(edge))) {
        return strings.roadwork;
      }
      return edge.isRough ? strings.roughRoad : '';
    }

    Map<String, Object> segment(RoadEdge edge) => {
      'from': edge.from,
      'to': edge.to,
      'rough': edge.isRough,
      'start': 0,
      'end': 1,
      if (edge is TrialStrokeEdge) ...{
        'strokeLength': edge.mapLength,
        'stroke': [
          for (final (index, point) in edge.points.indexed)
            [point.x, point.y, edge.fractionAt(index)],
        ],
      },
    };
    return jsonEncode({
      'trial': true,
      if (switch (level.hazard?.kind) {
        TrialHazardKind.rain ||
        TrialHazardKind.flood ||
        TrialHazardKind.storm => true,
        _ => false,
      })
        'event': 'rain',
      'trialRun': identityHashCode(run),
      if (run.followingDrawing && !run.finished) ...{
        'cargoLabel': strings.trialVehicleSlots(run.loadedSlots, run.capacity),
        if (run.headingForReload) 'reloadLabel': strings.trialDrawReloadPin,
      },
      'routeRevision': run.routeRevision,
      'reducedMotion': MediaQuery.disableAnimationsOf(context),
      'roughEvent': run.roughEvent,
      'roughDamage': run.roughDamage,
      'district': level.islands.length - 1,
      'depot': trialDepot,
      'depotLabel': strings.deliveryDepot,
      'nodes': {
        for (final node in level.graph.nodes.values)
          node.id: {
            'x': node.x,
            'y': node.y,
            'district': level.districtOf(node.id),
            if (node.id == trialDepot && level.depotSite != null)
              'site': [level.depotSite!.x, level.depotSite!.y],
            if (parcels[node.id] case final parcel?) ...{
              'name': trialPlaceName(context, parcel.place),
              'site': [
                level.curbsideBuildings[parcel.place]!.x,
                level.curbsideBuildings[parcel.place]!.y,
              ],
              'landmark': switch (parcel.place) {
                TrialPlace.florist => 'florist',
                TrialPlace.pier => 'pier',
                _ => parcel.id,
              },
            },
          },
      },
      'layout': {
        'positions': {
          for (final MapEntry(key: id, value: point) in level.points.entries)
            id: [point.x, point.y],
        },
        'islands': [
          for (final (index, island) in level.islands.indexed)
            {
              'center': [island.x, island.y],
              'size': [island.width, island.height],
              'theme': index == 0 ? (level.number - 1) % 3 : 1,
              'grass': index == 0 ? (level.number - 1) % 4 : 1,
              'lots': [
                for (final (x, y) in island.lots)
                  if (level.roadClearance((x: x, y: y)) >= 2.5 &&
                      level.curbsideBuildings.values.every(
                        (site) =>
                            (site.x - x).abs() >= 3 || (site.y - y).abs() >= 3,
                      ))
                    [x, y],
              ],
            },
        ],
      },
      'roads': [
        for (final edge in streets)
          {
            'from': edge.from,
            'to': edge.to,
            'label': roadLabel(edge),
            'gate': gate?.matches(edge) == true,
            'closed': level.isBlocked(edge, run.now),
            'surface': edge.isRough ? 'rough' : '',
          },
      ],
      'orders': [
        for (final parcel in level.parcels)
          {
            'id': parcel.id,
            'at': parcel.id,
            'label': trialPlaceName(context, parcel.place),
            'number': cargo.indexOf(parcel) + 1,
            'late': run.now > parcel.deadline || run.isDamaged(parcel),
            'done': run.arrivalOf(parcel) != null,
            'onTime': run.arrivalOf(parcel)?.onTime(parcel) == true,
            if (run.arrivalOf(parcel) case final arrival?)
              'outcome': arrival.outcomeFor(parcel).name,
            'enabled':
                run.canChoose(parcel) &&
                !(level.supportsDrawing && run.atDepot),
          },
      ],
      'interactive': !run.finished && !run.paused,
      'parked': run.node,
      if (run.strokeParked case final point? when run.active == null)
        'strokeParked': [point.x, point.y],
      'van': look == CourierLook.standard
          ? trialVehicleScene(run.level.vehicle)
          : look.name,
      'depotSkin': false,
      'scooterSkin': false,
      'minutes': 1,
      'segments': [if (!planning && run.active != null) segment(run.active!)],
      'trail': [
        if (!planning)
          for (final edge in run.trail) segment(edge),
      ],
      if (!planning && run.fork != null)
        'alternateTrail': [for (final edge in run.fork!.detour) segment(edge)],
    });
  }
}

class _FlatTrialMap extends StatelessWidget {
  const _FlatTrialMap({
    required this.run,
    required this.onSelect,
    required this.showLegend,
    required this.onDrawTo,
    required this.showDrawDemo,
  });

  final TrialRun run;
  final ValueChanged<TrialParcel> onSelect;
  final bool showLegend;
  final bool Function(TrialRoutePoint)? onDrawTo;
  final bool showDrawDemo;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final viewport = constraints.biggest;
      final width = run.level.islands.fold<int>(
        31,
        (span, island) => math.max(span, island.width + island.x.abs() * 2),
      );
      final height = run.level.islands.fold<int>(
        22,
        (span, island) => math.max(span, island.height + island.y.abs() * 2),
      );
      final scale = math.min(
        (viewport.width - 24) / width,
        (viewport.height - (showLegend ? 40 : 12)) / height,
      );
      final center = viewport.center(Offset(0, showLegend ? -9 : 0));
      Offset project(TrialRoutePoint point) =>
          center +
          Offset(point.x.toDouble() * scale, point.y.toDouble() * scale);
      Widget label(
        String node,
        TrialPoint place,
        String name,
        Color color,
        VoidCallback? onTap,
      ) {
        const width = 122.0;
        final point = project(place);
        final left = (point.dx - width / 2).clamp(
          2.0,
          math.max(2.0, viewport.width - width - 2),
        );
        return Positioned(
          left: left.toDouble(),
          top: math.max(2.0, point.dy - (run.level.supportsDrawing ? 39 : 28)),
          width: width,
          child: Center(
            child: Material(
              color: color,
              elevation: 2,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                key: ValueKey('trial-pin-$node'),
                onTap: onTap,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 7,
                    horizontal: 7,
                  ),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      color: Color(0xff213e41),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      final tracing = run.editingDrawing && onDrawTo != null;
      final rules = context.localization;
      Offset midpoint(String from, String to) => Offset.lerp(
        project(run.level.points[from]!),
        project(run.level.points[to]!),
        .5,
      )!;
      final drawnOrders = tracing
          ? run.drawingOrders.toSet()
          : const <TrialParcel>{};
      final board = Stack(
        fit: StackFit.expand,
        children: [
          if (tracing || run.followingDrawing)
            CustomPaint(
              painter: _TrialPainter(run, project, scale, 1, marks: tracing),
            )
          else
            TweenAnimationBuilder<double>(
              key: ValueKey((run, run.routeRevision, run.fork != null)),
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 620),
              curve: Curves.easeOutCubic,
              builder: (context, reveal, _) => CustomPaint(
                painter: _TrialPainter(run, project, scale, reveal),
              ),
            ),
          label(
            trialDepot,
            run.level.depotSite ?? run.level.points[trialDepot]!,
            tracing && run.drawingNeedsReload
                ? rules.trialDrawReloadPin
                : rules.deliveryDepot,
            tracing && run.drawingNeedsReload
                ? const Color(0xfff4bc61)
                : const Color(0xffc8eee4),
            null,
          ),
          for (final parcel in run.level.parcels)
            label(
              parcel.id,
              run.level.curbsideBuildings[parcel.place]!,
              trialPlaceName(context, parcel.place),
              run.arrivalOf(parcel) != null
                  ? const Color(0xffd0dfce)
                  : drawnOrders.contains(parcel)
                  ? const Color(0xffc8eee4)
                  : run.cargo.contains(parcel)
                  ? const Color(0xfff4bc61)
                  : const Color(0xfffff5db),
              run.canChoose(parcel) ? () => onSelect(parcel) : null,
            ),
          for (final parcel in run.level.parcels)
            if (run.arrivalOf(parcel) case final arrival?)
              _TrialPulse(
                key: ValueKey((run, parcel.id)),
                point: project(run.level.curbsideBuildings[parcel.place]!),
                outcome: arrival.outcomeFor(parcel),
              ),
          if (run.roughEvent > 0 && run.roughDamage)
            _TrialPulse(
              key: ValueKey((run, run.roughEvent)),
              point: project(run.level.points[run.node]!),
              outcome: TrialOutcome.damaged,
            ),
          for (final closure in run.level.scheduledClosures) ...[
            _FlatGate(
              point: midpoint(closure.from, closure.to),
              horizontalRoad:
                  run.level.points[closure.from]!.y ==
                  run.level.points[closure.to]!.y,
              closed: closure.blocks(run.now),
            ),
            if (tracing)
              _RouteMapBadge(
                point: midpoint(closure.from, closure.to) - const Offset(0, 17),
                text: rules.trialMapClosedWindow(
                  closure.closesAt,
                  closure.opensAt,
                ),
                color: const Color(0xff783e32),
              ),
          ],
          for (final fare in run.level.passes)
            _RouteMapBadge(
              point: midpoint(fare.from, fare.to) - const Offset(0, 15),
              text: rules.trialPassCoins(fare.coins),
              color: const Color(0xff79572b),
            ),
          if (run.followingDrawing && !run.finished)
            _RouteMapBadge(
              point: project(run.vehiclePosition) - const Offset(0, 16),
              text: rules.trialVehicleSlots(run.loadedSlots, run.capacity),
              color: const Color(0xff234348),
            ),
          if (run.headingForReload)
            _RouteMapBadge(
              point:
                  project(run.level.points[trialDepot]!) + const Offset(0, 16),
              text: rules.trialDrawReloadPin,
              color: const Color(0xff79572b),
            ),
          if (showLegend && run.fork == null)
            PositionedDirectional(
              bottom: 6,
              start: 8,
              end: 8,
              child: _TrialLegend(run: run),
            ),
        ],
      );
      if (!tracing) return board;
      return TrialRouteTouch(
        key: ObjectKey(run),
        run: run,
        project: project,
        unproject: (offset) {
          final local = (offset - center) / scale;
          return (x: local.dx, y: local.dy);
        },
        onDrawTo: onDrawTo!,
        showDemo: showDrawDemo,
        child: board,
      );
    },
  );
}

class _TrialPainter extends CustomPainter {
  _TrialPainter(
    this.run,
    this.project,
    this.scale,
    this.reveal, {
    this.marks = false,
  });

  final TrialRun run;
  final Offset Function(TrialRoutePoint) project;
  final double scale;
  final double reveal;
  final bool marks;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xffaedbd2);
    canvas.drawRect(Offset.zero & size, paint);
    for (final (index, island) in run.level.islands.indexed) {
      final ground = Rect.fromCenter(
        center: project((x: island.x, y: island.y)),
        width: island.width * scale,
        height: island.height * scale,
      );
      final tile = RRect.fromRectAndRadius(ground, Radius.circular(scale));
      canvas
        ..drawRRect(
          tile.shift(Offset(0, scale * .5)),
          paint..color = const Color(0xff4c8372),
        )
        ..drawRRect(
          tile,
          paint
            ..color = index == 0
                ? const Color(0xff91bf7c)
                : const Color(0xff80b7a8),
        );
      for (final (x, y) in island.lots) {
        if (run.level.roadClearance((x: x, y: y)) < 2.5 ||
            run.level.curbsideBuildings.values.any(
              (site) => (site.x - x).abs() < 3 && (site.y - y).abs() < 3,
            )) {
          continue;
        }
        final lot = Rect.fromCenter(
          center: project((x: x, y: y)),
          width: scale * 2.3,
          height: scale * 1.5,
        );
        canvas
          ..drawRect(
            lot.shift(Offset(scale * .24, scale * .4)),
            paint..color = const Color(0x4062402c),
          )
          ..drawRect(lot, paint..color = const Color(0xffe5ac75))
          ..drawRect(
            lot.deflate(scale * .15).translate(0, -scale * .2),
            paint..color = const Color(0xfffaca92),
          );
      }
    }
    void drawBuilding(TrialPoint site, String stop, Color color) {
      final building = project(site);
      final curb = project(run.level.points[stop]!);
      final footprint = Rect.fromCenter(
        center: building,
        width: scale * 2.3,
        height: scale * 1.7,
      );
      final span = building - curb;
      final roadEdge = span.dx == 0 || span.dy == 0 ? .82 : 1.16;
      if (span.distance > scale * (roadEdge + 1)) {
        final direction = span / span.distance;
        canvas.drawLine(
          curb + direction * scale * roadEdge,
          building - direction * scale,
          paint
            ..color = const Color(0xffc7ae8e)
            ..strokeWidth = scale * .46,
        );
      }
      canvas.drawRect(footprint, paint..color = color);
    }

    for (final parcel in run.level.parcels) {
      drawBuilding(
        run.level.curbsideBuildings[parcel.place]!,
        parcel.id,
        const Color(0xffffd198),
      );
    }
    if (run.level.depotSite case final site?) {
      drawBuilding(site, trialDepot, const Color(0xfff2ca79));
    }
    final streets = run.level.graph.edges.where(
      (edge) => edge.from.compareTo(edge.to) < 0,
    );
    Offset point(String id) => project(run.level.points[id]!);
    paint.strokeCap = StrokeCap.round;
    for (final edge in streets) {
      canvas.drawLine(
        point(edge.from),
        point(edge.to),
        paint
          ..color = const Color(0xfff2e8c4)
          ..strokeWidth = scale * 1.68,
      );
    }
    for (final edge in streets) {
      final closed = run.level.isBlocked(edge, run.now);
      canvas.drawLine(
        point(edge.from),
        point(edge.to),
        paint
          ..color = closed
              ? const Color(0xffa54938)
              : edge.isRough
              ? const Color(0xff875f49)
              : const Color(0xff436175)
          ..strokeWidth = scale * 1.28,
      );
    }
    if (marks) {
      for (final parcel in run.level.parcels) {
        final stop = point(parcel.id);
        canvas
          ..drawCircle(
            stop,
            math.max(5.5, scale * .37),
            paint..color = const Color(0xff223d4a),
          )
          ..drawCircle(
            stop,
            math.max(3.5, scale * .23),
            paint
              ..color = run.drawingOrders.contains(parcel)
                  ? const Color(0xff9ee6cc)
                  : const Color(0xffffd285),
          );
      }
    }

    void trace(
      List<RoadEdge> path,
      Color color,
      double shift, {
      double passed = 0,
    }) {
      final span = path.fold<double>(
        0,
        (length, edge) => length + (point(edge.to) - point(edge.from)).distance,
      );
      var remaining = span * reveal;
      for (final (index, edge) in path.indexed) {
        final behind = index == 0 ? passed : 0.0;
        final a = point(edge.from);
        final b = point(edge.to);
        final side = a.dx == b.dx ? Offset(shift, 0) : Offset(0, shift);
        final from = a + side;
        final to = b + side;
        final length = (to - from).distance;
        if (length <= 0 || remaining <= 0) break;
        final limit = (remaining / length).clamp(0.0, 1.0);
        final tip = Offset.lerp(from, to, limit)!;
        canvas.drawLine(
          Offset.lerp(from, to, math.min(behind, limit))!,
          tip,
          paint
            ..color = color.withValues(alpha: .30)
            ..strokeWidth = scale * .32,
        );
        final count = math.max(1, (length / (scale * .75)).round());
        for (var i = 0; i < count; i++) {
          if ((i + .16) / count >= limit) break;
          final fade = trailFade((i + .41) / count, behind);
          if (fade <= 0) continue;
          final start = Offset.lerp(from, to, (i + .16) / count)!;
          final end = Offset.lerp(
            from,
            to,
            math.min(limit, (i + .67) / count),
          )!;
          canvas.drawLine(
            start,
            end,
            paint
              ..color = color.withValues(alpha: fade)
              ..strokeWidth = scale * .20 * (.4 + .6 * fade),
          );
        }
        if (limit < 1) {
          canvas.drawCircle(tip, scale * .28, paint..color = color);
        }
        remaining -= length;
      }
    }

    final trail = run.trail;
    final passed = trail.firstOrNull == run.active ? run.edgeProgress : 0.0;
    if (trail.firstOrNull is TrialStrokeEdge) {
      final ink = Path();
      for (final (index, road) in trail.cast<TrialStrokeEdge>().indexed) {
        final start = index == 0 ? passed : 0.0;
        final tip = project(road.pointAt(start));
        if (index == 0) ink.moveTo(tip.dx, tip.dy);
        for (final (sample, point) in road.points.indexed) {
          if (road.fractionAt(sample) <= start) continue;
          final projected = project(point);
          ink.lineTo(projected.dx, projected.dy);
        }
      }
      paint
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      canvas
        ..drawPath(
          ink,
          paint
            ..color = const Color(0xff32424c)
            ..strokeWidth = math.max(5, scale * .52),
        )
        ..drawPath(
          ink,
          paint
            ..color = const Color(0xffffdc79)
            ..strokeWidth = math.max(3, scale * .30),
        );
      paint.style = PaintingStyle.fill;
    } else {
      trace(trail, const Color(0xffffdc79), 0, passed: passed);
    }
    if (run.fork case final fork?) {
      trace(fork.detour, const Color(0xff92dbbf), scale * .27);
    }
    final depot = project(run.level.points[trialDepot]!);
    if (marks && run.drawingNeedsReload) {
      canvas.drawCircle(
        depot,
        math.max(12, scale * 1.12),
        paint..color = const Color(0xffffca6c),
      );
    }
    canvas.drawCircle(
      depot,
      scale * .94,
      paint..color = const Color(0xff24444a),
    );
    final position = project(run.strokeParked ?? run.level.points[run.node]!);
    final edge = run.active;
    final cursor = switch (edge) {
      TrialStrokeEdge() => project(edge.pointAt(run.edgeProgress)),
      null =>
        run.strokeParked != null ? position : position + Offset(0, scale * .72),
      _ => Offset.lerp(
        position,
        project(run.level.points[edge.to]!),
        run.edgeProgress,
      )!,
    };
    final shake = edge?.isRough == true
        ? math.sin(run.edgeProgress * 24 * math.pi) * scale * .16
        : 0.0;
    if (edge != null) {
      final ahead = edge is TrialStrokeEdge
          ? project(edge.pointAt(run.edgeProgress + .01)) -
                project(edge.pointAt(run.edgeProgress - .01))
          : project(run.level.points[edge.to]!) - position;
      final direction = ahead.distance == 0
          ? Offset.zero
          : ahead / ahead.distance;
      for (var puff = 0; puff < 4; puff++) {
        final age = (run.now * 1.6 + puff / 4) % 1;
        canvas.drawCircle(
          cursor -
              direction * scale * (.75 + age * 1.3) +
              Offset(0, -age * scale * .45),
          scale * (.16 + age * .26),
          paint
            ..color = const Color(0xfffffbec).withValues(alpha: (1 - age) * .6),
        );
      }
    }
    final (length, depth) = switch (run.level.vehicle) {
      TrialVehicle.rentedScooter || TrialVehicle.scooter => (.85, .55),
      TrialVehicle.van => (1.15, .75),
      TrialVehicle.truck => (1.45, .8),
    };
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: cursor + Offset(shake, -shake.abs()),
          width: scale * length,
          height: scale * depth,
        ),
        Radius.circular(scale * .16),
      ),
      paint
        ..color = run.level.vehicle == TrialVehicle.rentedScooter
            ? const Color(0xffb7ab95)
            : const Color(0xfff3ad4a),
    );
  }

  @override
  bool shouldRepaint(_TrialPainter oldDelegate) => true;
}

class _RouteMapBadge extends StatelessWidget {
  const _RouteMapBadge({
    required this.point,
    required this.text,
    required this.color,
  });

  final Offset point;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Positioned(
    left: point.dx - 35,
    top: point.dy - 10,
    width: 70,
    child: IgnorePointer(
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xfffff5db),
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FlatGate extends StatelessWidget {
  const _FlatGate({
    required this.point,
    required this.horizontalRoad,
    required this.closed,
  });

  final Offset point;
  final bool horizontalRoad;
  final bool closed;

  @override
  Widget build(BuildContext context) => Positioned(
    left: point.dx - 16,
    top: point.dy - 16,
    width: 32,
    height: 32,
    child: IgnorePointer(
      child: Center(
        child: AnimatedRotation(
          turns: horizontalRoad == closed ? .25 : 0,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 340),
            width: 26,
            height: 6,
            decoration: BoxDecoration(
              color: closed ? const Color(0xffcd5037) : const Color(0xff63bb98),
              border: Border.all(color: Colors.white, width: 1.5),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    ),
  );
}

class _TrialLegend extends StatelessWidget {
  const _TrialLegend({required this.run});

  final TrialRun run;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xff24444a),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Wrap(
              spacing: 12,
              runSpacing: 2,
              alignment: WrapAlignment.center,
              children: [
                _LegendItem(
                  color: const Color(0xffa3b7c5),
                  label: strings.trialPaved,
                ),
                if (run.level.graph.edges.any((edge) => edge.isRough))
                  _LegendItem(
                    color: const Color(0xffe6a76e),
                    label: strings.trialRoughLeg,
                  ),
                if (run.level.gate case final gate?)
                  _LegendItem(
                    color: gate.blocks(run.now)
                        ? const Color(0xfff4907b)
                        : const Color(0xff91dbbc),
                    label: gate.blocks(run.now)
                        ? strings.trialClosedLeg
                        : run.level.gateIsBridge
                        ? strings.trialBridge
                        : strings.roadwork,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 9, color: color),
      const SizedBox(width: 4),
      Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _TrialPulse extends StatelessWidget {
  const _TrialPulse({super.key, required this.point, required this.outcome});

  final Offset point;
  final TrialOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final bad = outcome == TrialOutcome.late || outcome == TrialOutcome.damaged;
    final icon = switch (outcome) {
      TrialOutcome.early => Icons.thumb_up_rounded,
      TrialOutcome.onTime => Icons.check_circle_outline_rounded,
      TrialOutcome.late => Icons.sentiment_very_dissatisfied_rounded,
      TrialOutcome.damaged => Icons.warning_amber_rounded,
    };
    return Positioned(
      top: math.max(42, point.dy - 30),
      left: point.dx - 15,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1550),
          builder: (context, progress, child) => Opacity(
            opacity: ((1 - progress) * 3.5).clamp(0, 1),
            child: Transform.translate(
              offset: Offset(0, -14 * progress),
              child: Transform.scale(
                scale: (.65 + progress * 2.8).clamp(.65, 1),
                child: child,
              ),
            ),
          ),
          child: CircleAvatar(
            radius: 16,
            backgroundColor: bad
                ? const Color(0xfff2a18d)
                : const Color(0xff98ddba),
            child: Icon(icon, color: const Color(0xff24444a), size: 22),
          ),
        ),
      ),
    );
  }
}

/// The Godot courier model for [vehicle].
String trialVehicleScene(TrialVehicle vehicle) => switch (vehicle) {
  TrialVehicle.rentedScooter => 'rented',
  TrialVehicle.scooter => 'scooter',
  TrialVehicle.van => 'van',
  TrialVehicle.truck => 'truck',
};

/// Returns how visible a route dash at [at] along its street is once the van has covered [passed] of it.
double trailFade(double at, double passed) => passed <= 0
    ? 1
    : ((at - passed + trailFadeSpan) / trailFadeSpan).clamp(0.0, 1.0);

const trailFadeSpan = .18;
