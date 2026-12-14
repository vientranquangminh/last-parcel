import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../data/model/delivery_trial.dart';
import '../../data/model/road_graph.dart';
import 'godot_city_view.dart';

String trialPlaceName(BuildContext context, TrialPlace place) {
  final strings = context.localization;
  return switch (place) {
    TrialPlace.bakery => strings.deliveryBakery,
    TrialPlace.market => strings.deliveryMarket,
    TrialPlace.florist => strings.deliveryFlowerShop,
    TrialPlace.clinic => strings.placeClinic,
    TrialPlace.factory => strings.factoryStop,
    TrialPlace.pier => strings.placeFerryPier,
  };
}

class TrialMap extends StatelessWidget {
  const TrialMap({super.key, required this.run, required this.onSelect});

  final TrialRun run;
  final ValueChanged<TrialParcel> onSelect;

  @override
  Widget build(BuildContext context) {
    final fallback = _FlatTrialMap(run: run, onSelect: onSelect);
    return GodotCityView(
      scene: GodotCityView.supported ? _scene(context) : '',
      fallback: fallback,
      progress: run.active == null ? null : run.edgeProgress,
      canRotate: false,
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
    Map<String, Object> segment(RoadEdge edge) => {
      'from': edge.from,
      'to': edge.to,
      'start': 0,
      'end': 1,
    };
    return jsonEncode({
      'trial': true,
      'district': level.islands.length - 1,
      'depot': trialDepot,
      'depotLabel': strings.deliveryDepot,
      'nodes': {
        for (final node in level.graph.nodes.values)
          node.id: {
            'x': node.x,
            'y': node.y,
            'district': level.districtOf(node.id),
            if (parcels[node.id] case final parcel?) ...{
              'name': trialPlaceName(context, parcel.place),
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
              'theme': index == 0 ? level.number - 1 : 1,
              'grass': index == 0 ? (level.number - 1) % 4 : 1,
              'lots': [
                for (final (x, y) in island.lots) [x, y],
              ],
            },
        ],
      },
      'roads': [
        for (final edge in streets)
          {
            'from': edge.from,
            'to': edge.to,
            'label': gate?.matches(edge) == true
                ? strings.trialBridge
                : edge.isRough
                ? strings.roughRoad
                : '',
            'closed': gate?.matches(edge) == true && gate!.blocks(run.now),
            'surface': edge.isRough ? 'rough' : '',
          },
      ],
      'orders': [
        for (final parcel in level.parcels)
          if (run.arrivalOf(parcel) == null)
            {
              'id': parcel.id,
              'at': parcel.id,
              'label': trialPlaceName(context, parcel.place),
              'number': cargo.indexOf(parcel) + 1,
              'badge': cargo.contains(parcel)
                  ? '${cargo.indexOf(parcel) + 1}'
                  : String.fromCharCode(65 + level.parcels.indexOf(parcel)),
              'late': run.now > parcel.deadline,
            },
      ],
      'interactive': !run.finished && !run.paused,
      'parked': run.node,
      'van': 'van',
      'depotSkin': false,
      'scooterSkin': false,
      'minutes': 1,
      'segments': [if (run.active case final edge?) segment(edge)],
      'trail': [for (final edge in run.trail) segment(edge)],
    });
  }
}

class _FlatTrialMap extends StatelessWidget {
  const _FlatTrialMap({required this.run, required this.onSelect});

  final TrialRun run;
  final ValueChanged<TrialParcel> onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final viewport = constraints.biggest;
      final scale = math.min(
        (viewport.width - 12) / 30,
        (viewport.height - 12) / 22,
      );
      final center = viewport.center(Offset.zero);
      Offset project(TrialPoint point) =>
          center + Offset(point.x * scale, point.y * scale);
      return Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _TrialPainter(run, project, scale)),
          for (final (index, parcel) in run.level.parcels.indexed)
            if (run.arrivalOf(parcel) == null)
              Positioned(
                left: project(run.level.points[parcel.id]!).dx - 20,
                top: project(run.level.points[parcel.id]!).dy - 28,
                child: Semantics(
                  label: trialPlaceName(context, parcel.place),
                  child: IconButton.filled(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: run.cargo.contains(parcel)
                          ? const Color(0xfff4bc61)
                          : const Color(0xfffff5db),
                      foregroundColor: const Color(0xff213e41),
                    ),
                    onPressed: run.canChoose(parcel)
                        ? () => onSelect(parcel)
                        : null,
                    icon: Text(
                      run.cargo.contains(parcel)
                          ? '${run.cargo.indexOf(parcel) + 1}'
                          : String.fromCharCode(65 + index),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
        ],
      );
    },
  );
}

class _TrialPainter extends CustomPainter {
  _TrialPainter(this.run, this.project, this.scale);

  final TrialRun run;
  final Offset Function(TrialPoint) project;
  final double scale;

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
    for (final edge in run.level.graph.edges.where(
      (edge) => edge.from.compareTo(edge.to) < 0,
    )) {
      final from = project(run.level.points[edge.from]!);
      final to = project(run.level.points[edge.to]!);
      final gate = run.level.gate;
      final closed = gate?.matches(edge) == true && gate!.blocks(run.now);
      paint.strokeCap = StrokeCap.round;
      canvas
        ..drawLine(
          from,
          to,
          paint
            ..color = const Color(0xfff2e8c4)
            ..strokeWidth = scale * 1.68,
        )
        ..drawLine(
          from,
          to,
          paint
            ..color = closed
                ? const Color(0xffa54938)
                : edge.isRough
                ? const Color(0xff875f49)
                : const Color(0xff436175)
            ..strokeWidth = scale * 1.28,
        );
      if (closed) {
        final middle = (from + to) / 2;
        final barrier = from.dx == to.dx ? Offset(scale, 0) : Offset(0, scale);
        canvas.drawLine(
          middle - barrier,
          middle + barrier,
          paint
            ..color = const Color(0xffff7654)
            ..strokeWidth = scale * .48,
        );
      }
    }
    for (final edge in run.trail) {
      final from = project(run.level.points[edge.from]!);
      final to = project(run.level.points[edge.to]!);
      final count = math.max(1, ((to - from).distance / (scale * .75)).round());
      for (var i = 0; i < count; i++) {
        final start = Offset.lerp(from, to, (i + .16) / count)!;
        final end = Offset.lerp(from, to, (i + .57) / count)!;
        canvas.drawLine(
          start,
          end,
          paint
            ..color = const Color(0xffffdc79)
            ..strokeWidth = scale * .20,
        );
      }
    }
    final depot = project(run.level.points[trialDepot]!);
    canvas.drawCircle(
      depot,
      scale * .94,
      paint..color = const Color(0xff24444a),
    );
    final position = project(run.level.points[run.node]!);
    final edge = run.active;
    final cursor = edge == null
        ? position + Offset(0, scale * .72)
        : Offset.lerp(
            position,
            project(run.level.points[edge.to]!),
            run.edgeProgress,
          )!;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: cursor,
          width: scale * 1.15,
          height: scale * .75,
        ),
        Radius.circular(scale * .16),
      ),
      paint..color = const Color(0xfff3ad4a),
    );
  }

  @override
  bool shouldRepaint(_TrialPainter oldDelegate) => true;
}
