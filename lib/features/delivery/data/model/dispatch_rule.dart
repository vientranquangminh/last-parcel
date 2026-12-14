import 'package:equatable/equatable.dart';

import 'delivery_plan.dart';
import 'garage.dart';
import 'road_graph.dart';

/// A saved rule that sends a second vehicle on its own route.
class DispatchRule extends Equatable {
  const DispatchRule({
    required this.vehicle,
    this.orderType,
    this.cargoLimit = 2,
    this.returnBy = 120,
    this.paused = false,
  });

  static const maxStops = 3;
  static const minReturn = 30;
  static const maxReturn = 180;
  static const maxCargo = 10;

  final FleetVehicle vehicle;
  final OrderType? orderType;
  final int cargoLimit;
  final int returnBy;
  final bool paused;

  bool get isValid =>
      cargoLimit >= 1 &&
      cargoLimit <= maxCargo &&
      returnBy >= minReturn &&
      returnBy <= maxReturn;

  /// Returns whether [order] matches the rule's order type and cargo limit.
  bool accepts(DeliveryOrder order) =>
      (orderType == null || order.type == orderType) &&
      order.size <= cargoLimit;

  /// Returns a copy of the rule with the given fields replaced.
  DispatchRule copyWith({
    FleetVehicle? vehicle,
    OrderType? orderType,
    bool anyType = false,
    int? cargoLimit,
    int? returnBy,
    bool? paused,
  }) => DispatchRule(
    vehicle: vehicle ?? this.vehicle,
    orderType: anyType ? null : orderType ?? this.orderType,
    cargoLimit: cargoLimit ?? this.cargoLimit,
    returnBy: returnBy ?? this.returnBy,
    paused: paused ?? this.paused,
  );

  @override
  List<Object?> get props => [vehicle, orderType, cargoLimit, returnBy, paused];
}

/// Plans the most profitable route [rule] can launch from orders nobody holds.
DeliveryPlan? planAutoDispatch({
  required RoadGraph graph,
  required DeliveryVehicle vehicle,
  required DispatchRule rule,
  required List<DeliveryOrder> offers,
  required Iterable<DeliveryOrder> reserved,
  required double shiftMinutes,
}) {
  final held = reserved.map((order) => order.id).toSet();
  final load = rule.cargoLimit < vehicle.capacity
      ? rule.cargoLimit
      : vehicle.capacity;
  final eligible = [
    for (final order in offers)
      if (!held.contains(order.id) && rule.accepts(order) && order.size <= load)
        order,
  ];
  DeliveryPlan? best;
  void consider(List<DeliveryOrder> route) {
    final plan = planDelivery(
      graph: graph,
      vehicle: vehicle,
      orders: route,
      shiftMinutes: shiftMinutes,
    );
    if (!plan.canDispatch ||
        plan.load > load ||
        plan.lateCount > 0 ||
        plan.returnMinutes > rule.returnBy ||
        plan.profit <= 0) {
      return;
    }
    if (best == null ||
        plan.profit > best!.profit ||
        (plan.profit == best!.profit &&
            plan.returnMinutes < best!.returnMinutes)) {
      best = plan;
    }
  }

  void extend(List<DeliveryOrder> route) {
    if (route.isNotEmpty) consider(route);
    if (route.length == DispatchRule.maxStops) return;
    for (final order in eligible) {
      if (!route.contains(order)) extend([...route, order]);
    }
  }

  extend(const []);
  return best;
}
