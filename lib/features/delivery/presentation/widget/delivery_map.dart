import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/widgets/app_tap_target.dart';
import '../../../../gen/assets.gen.dart';
import '../../data/model/daily_offers.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/road_graph.dart';
import '../../data/model/garage.dart';
import '../../data/repository/cosmetic_store.dart';
import 'garage_panel.dart';

class DeliveryMap extends StatelessWidget {
  const DeliveryMap({
    super.key,
    required this.graph,
    required this.orders,
    required this.vehicle,
    required this.plan,
    required this.available,
    required this.onToggle,
    this.journeyProgress,
    this.cosmetics = const {},
    this.event,
    this.reactions,
    this.parkedNodeId,
  });

  final DayEvent? event;
  final List<MapReaction>? reactions;
  final String? parkedNodeId;

  /// Returns the customer reactions to show, timed in plan minutes.
  List<MapReaction> get shownReactions =>
      reactions ??
      [
        for (final stop in plan.stops)
          (
            id: stop.order.id,
            nodeId: stop.order.destinationNodeId,
            at: stop.completionMinutes,
            mood: stop.mood,
            earned: stop.earned,
          ),
      ];

  final Set<Cosmetic> cosmetics;
  final RoadGraph graph;
  final List<DeliveryOrder> orders;
  final DeliveryPlan plan;
  final FleetVehicle vehicle;
  final List<DeliveryOrder> available;
  final ValueChanged<DeliveryOrder>? onToggle;
  final double? journeyProgress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.localization;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final courier = journeyProgress == null ? null : _courierPosition(size);
        return Stack(
          fit: StackFit.expand,
          children: [
            if (graph.layout == null)
              Assets.delivery.residentialArt.image(
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              )
            else
              ColoredBox(color: colors.surfaceContainerHighest),
            CustomPaint(
              painter: _RoadPainter(
                graph: graph,
                route: plan.segments,
                road: colors.surface.withValues(alpha: .92),
                edge: colors.onSurface.withValues(alpha: .48),
                routeColor: colors.secondaryContainer,
                junctionRadius: 3.r,
                routeWidth: 5.r,
              ),
            ),
            _at(
              _point(graph.depot, size),
              cosmetics.contains(Cosmetic.depot)
                  ? Assets.delivery.supporterDepot.image(
                      fit: BoxFit.contain,
                      semanticLabel: strings.deliveryDepot,
                    )
                  : _MapMarker(
                      label: strings.deliveryDepot,
                      icon: Icons.warehouse_outlined,
                      background: colors.onSurface,
                      foreground: colors.surface,
                    ),
            ),
            for (final edge in graph.edges)
              if (edge.from.compareTo(edge.to) < 0 &&
                  (edge.isClosed ||
                      edge.isRough ||
                      DayEvent.isJammed(edge, event)))
                _at(
                  Offset.lerp(
                    _point(graph.nodes[edge.from]!, size),
                    _point(graph.nodes[edge.to]!, size),
                    .5,
                  )!,
                  IgnorePointer(
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.surface,
                        ),
                        child: Icon(
                          edge.isClosed
                              ? Icons.block
                              : edge.isRough
                              ? Icons.warning_amber
                              : Icons.traffic,
                          semanticLabel: edge.isClosed
                              ? strings.roadwork
                              : edge.isRough
                              ? strings.roughRoad
                              : strings.congestion,
                          color: colors.error,
                          size: 20.r,
                        ),
                      ),
                    ),
                  ),
                ),
            for (final order in available)
              _at(
                _point(graph.nodes[order.destinationNodeId]!, size),
                _orderMarker(context, order),
              ),
            if (journeyProgress case final progress?)
              for (final reaction in shownReactions)
                if (progress * plan.returnMinutes >= reaction.at)
                  _at(
                    _point(graph.nodes[reaction.nodeId]!, size) -
                        Offset(0, 36.r),
                    CustomerReaction(
                      key: ValueKey('reaction-${reaction.id}'),
                      mood: reaction.mood,
                    ),
                  ),
            if (courier != null)
              _at(
                courier,
                IgnorePointer(
                  child:
                      vehicle == FleetVehicle.scooter &&
                          cosmetics.contains(Cosmetic.scooter)
                      ? Assets.delivery.scooterSkin.image(
                          fit: BoxFit.contain,
                          semanticLabel: strings.scooterName,
                        )
                      : vehicleSprite(context, vehicle),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _orderMarker(BuildContext context, DeliveryOrder order) {
    final index = orders.indexOf(order);
    final stop = plan.stops.where((stop) => stop.order == order).firstOrNull;
    final colors = Theme.of(context).colorScheme;
    final strings = context.localization;
    final destination = deliveryDestination(context, order);
    final label = switch (stop?.isOnTime) {
      false => strings.markerLate(index + 1, destination),
      _ when index >= 0 => strings.markerStop(index + 1, destination),
      _ => destination,
    };
    return _MapMarker(
      label: label,
      number: index < 0 ? null : index + 1,
      late: stop?.isOnTime == false,
      icon: Icons.inventory_2_outlined,
      background: switch (stop?.isOnTime) {
        false => colors.error,
        _ when index >= 0 => colors.secondaryContainer,
        _ => colors.surface,
      },
      foreground: switch (stop?.isOnTime) {
        false => colors.onError,
        _ when index >= 0 => colors.onSecondaryContainer,
        _ => colors.onSurface,
      },
      onTap: onToggle == null ? null : () => onToggle!(order),
    );
  }

  Positioned _at(Offset point, Widget child) => Positioned(
    left: point.dx - 24.r,
    top: point.dy - 24.r,
    width: 48.r,
    height: 48.r,
    child: child,
  );

  Offset _courierPosition(Size size) {
    final minutes = journeyProgress! * plan.returnMinutes;
    var position = _point(
      graph.nodes[parkedNodeId ?? graph.depot.id] ?? graph.depot,
      size,
    );
    for (final segment in plan.segments) {
      if (minutes < segment.start) break;
      final from = _point(graph.nodes[segment.edge.from]!, size);
      final to = _point(graph.nodes[segment.edge.to]!, size);
      if (minutes <= segment.end) {
        return Offset.lerp(
          from,
          to,
          (minutes - segment.start) / (segment.end - segment.start),
        )!;
      }
      position = to;
    }
    return position;
  }
}

String deliveryDestination(BuildContext context, DeliveryOrder order) =>
    deliveryStopName(context, order.destinationNodeId);

/// A customer's reaction at [nodeId], shown from minute [at] of the journey.
typedef MapReaction = ({
  String id,
  String nodeId,
  double at,
  CustomerMood mood,
  int earned,
});

/// A customer's face that pops up when their parcel arrives.
class CustomerReaction extends StatelessWidget {
  const CustomerReaction({super.key, required this.mood});

  final CustomerMood mood;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.localization;
    final (icon, color, label) = switch (mood) {
      CustomerMood.happy => (
        Icons.sentiment_very_satisfied,
        colors.tertiary,
        strings.customerHappy,
      ),
      CustomerMood.satisfied => (
        Icons.sentiment_satisfied,
        colors.primary,
        strings.customerSatisfied,
      ),
      CustomerMood.angry => (
        Icons.sentiment_very_dissatisfied,
        colors.error,
        strings.customerAngry,
      ),
    };
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AppParams.reactionPop,
        curve: Curves.elasticOut,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.surface,
            ),
            child: Icon(icon, color: color, size: 28.r, semanticLabel: label),
          ),
        ),
      ),
    );
  }
}

/// The kind of building that marks a delivery address on the map.
enum DeliveryLandmark {
  cafe,
  plaza,
  park,
  bakery,
  warehouse,
  mansion,
  factory,
  market,
  florist,
  pier,
  lighthouse,
  school,
  clinic,
}

/// Returns the landmark drawn for the address at [nodeId], if it is one.
DeliveryLandmark? deliveryLandmark(String nodeId) => switch (nodeId) {
  'west' => DeliveryLandmark.cafe,
  'square' => DeliveryLandmark.plaza,
  'park' => DeliveryLandmark.park,
  'bakery' => DeliveryLandmark.bakery,
  'north' => DeliveryLandmark.warehouse,
  'center' => DeliveryLandmark.mansion,
  'east' => DeliveryLandmark.factory,
  'market' => DeliveryLandmark.market,
  'flower' => DeliveryLandmark.florist,
  'h_fish' => DeliveryLandmark.market,
  'h_square' => DeliveryLandmark.plaza,
  'h_cafe' => DeliveryLandmark.cafe,
  'h_flower' => DeliveryLandmark.florist,
  'h_pier' => DeliveryLandmark.pier,
  'h_ship' => DeliveryLandmark.factory,
  'h_light' => DeliveryLandmark.lighthouse,
  'h_master' => DeliveryLandmark.mansion,
  'h_ware' => DeliveryLandmark.warehouse,
  'h_school' => DeliveryLandmark.school,
  'o_school' => DeliveryLandmark.school,
  'o_bakery' => DeliveryLandmark.bakery,
  'o_temple' => DeliveryLandmark.plaza,
  'o_market' => DeliveryLandmark.market,
  'o_clinic' => DeliveryLandmark.clinic,
  'o_florist' => DeliveryLandmark.florist,
  'o_tea' => DeliveryLandmark.cafe,
  'o_mansion' => DeliveryLandmark.mansion,
  _ => null,
};

/// Returns the localized name of the address at [nodeId].
String deliveryStopName(BuildContext context, String nodeId) {
  final strings = context.localization;
  return switch (nodeId) {
    'bakery' => strings.deliveryBakery,
    'flower' => strings.deliveryFlowerShop,
    'park' => strings.deliveryPark,
    'center' => strings.vipDestination,
    'west' => strings.riverCafe,
    'square' => strings.townSquare,
    'north' => strings.warehouseStop,
    'east' => strings.factoryStop,
    'h_fish' => strings.placeFishMarket,
    'h_square' => strings.placeHarborSquare,
    'h_cafe' => strings.placeSeasideCafe,
    'h_flower' => strings.placeFlowerStall,
    'h_pier' => strings.placeFerryPier,
    'h_ship' => strings.placeShipyard,
    'h_light' => strings.placeLighthouse,
    'h_master' => strings.placeHarbormaster,
    'h_school' => strings.placeHarborSchool,
    'o_school' => strings.placeOldSchool,
    'o_bakery' => strings.placeOldBakery,
    'o_temple' => strings.placeTempleSquare,
    'o_market' => strings.placeNightMarket,
    'o_clinic' => strings.placeClinic,
    'o_tea' => strings.placeTeaHouse,
    'o_mansion' => strings.placeOldMansion,
    'h_ware' => strings.warehouseStop,
    'o_florist' => strings.deliveryFlowerShop,
    _ => strings.deliveryMarket,
  };
}

Offset _point(RoadNode node, Size size) =>
    Offset(node.x * size.width, node.y * size.height);

class _MapMarker extends StatelessWidget {
  const _MapMarker({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    this.number,
    this.late = false,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final int? number;
  final bool late;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: onTap != null,
      selected: onTap == null ? null : number != null,
      onTap: onTap,
      child: ExcludeSemantics(
        child: AppTapTarget(
          onTap: onTap,
          builder: (context, focused, hovered) => Center(
            child: Container(
              width: 34.r,
              height: 34.r,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
                border: Border.all(
                  color: foreground.withValues(
                    alpha: focused || hovered ? 1 : .45,
                  ),
                  width: 1.5.r,
                ),
              ),
              child: number == null
                  ? Icon(icon, size: 17.r, color: foreground)
                  : Text(
                      late ? '$number!' : '$number',
                      style: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(color: foreground),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoadPainter extends CustomPainter {
  const _RoadPainter({
    required this.graph,
    required this.route,
    required this.road,
    required this.edge,
    required this.routeColor,
    required this.junctionRadius,
    required this.routeWidth,
  });

  final RoadGraph graph;
  final List<TimedRoadEdge> route;
  final Color road;
  final Color edge;
  final Color routeColor;
  final double junctionRadius;
  final double routeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final visibleRoads = <(String, String), RoadEdge>{};
    for (final road in graph.edges.where((road) => !road.isClosed)) {
      final key = road.from.compareTo(road.to) < 0
          ? (road.from, road.to)
          : (road.to, road.from);
      visibleRoads[key] = road;
    }

    final casing = Paint()
      ..color = edge
      ..strokeWidth = routeWidth * 1.75
      ..strokeCap = StrokeCap.round;
    final pavement = Paint()
      ..color = road
      ..strokeWidth = routeWidth * 1.3
      ..strokeCap = StrokeCap.round;
    final highlight = Paint()
      ..color = routeColor
      ..strokeWidth = routeWidth
      ..strokeCap = StrokeCap.round;
    for (final road in visibleRoads.values) {
      _drawEdge(canvas, size, road, casing);
    }
    for (final road in visibleRoads.values) {
      _drawEdge(canvas, size, road, pavement);
    }
    for (final leg in route) {
      _drawEdge(canvas, size, leg.edge, highlight);
    }
    for (final node in graph.nodes.values.where(
      (node) => node.kind == RoadNodeKind.junction,
    )) {
      canvas.drawCircle(
        _point(node, size),
        junctionRadius,
        Paint()..color = edge,
      );
    }
  }

  void _drawEdge(Canvas canvas, Size size, RoadEdge edge, Paint paint) {
    canvas.drawLine(
      _point(graph.nodes[edge.from]!, size),
      _point(graph.nodes[edge.to]!, size),
      paint,
    );
  }

  @override
  bool shouldRepaint(_RoadPainter oldDelegate) =>
      oldDelegate.graph != graph ||
      oldDelegate.route != route ||
      oldDelegate.road != road ||
      oldDelegate.edge != edge ||
      oldDelegate.routeColor != routeColor ||
      oldDelegate.routeWidth != routeWidth ||
      oldDelegate.junctionRadius != junctionRadius;
}
