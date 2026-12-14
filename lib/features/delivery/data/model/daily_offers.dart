import 'dart:math';

import 'delivery_plan.dart';
import 'delivery_reward.dart';
import 'prototype_day.dart';
import 'road_graph.dart';

class DailyOffers {
  DailyOffers(this.graph, Iterable<DeliveryOrder> offers)
    : orders = List.unmodifiable(offers);

  final RoadGraph graph;
  final List<DeliveryOrder> orders;
}

const _ranges = {
  OrderType.standard: (
    reward: (28, 48),
    slack: (28, 54),
    size: (1, 1),
    service: (8, 15),
  ),
  OrderType.express: (
    reward: (34, 52),
    slack: (5, 16),
    size: (1, 1),
    service: (3, 6),
  ),
  OrderType.fragile: (
    reward: (58, 83),
    slack: (14, 29),
    size: (2, 2),
    service: (12, 20),
  ),
  OrderType.oversized: (
    reward: (80, 124),
    slack: (16, 34),
    size: (3, 5),
    service: (24, 38),
  ),
};

enum District {
  residential(1, 0),
  commercial(6, 8),
  industrial(16, 30);

  const District(this.firstDay, this.goal);
  final int firstDay;
  final int goal;

  static District current(int day, int onTime) =>
      values.lastWhere((d) => day >= d.firstDay && onTime >= d.goal);

  bool includes(RoadNode node) => values.byName(node.districtId).index <= index;

  bool includesRoad(RoadGraph graph, RoadEdge edge) =>
      includes(graph.nodes[edge.from]!) && includes(graph.nodes[edge.to]!);

  RoadGraph openRoads(RoadGraph graph) {
    final changes = <String, RoadEdge>{
      for (final edge in graph.edges)
        if (!edge.isClosed && !includesRoad(graph, edge))
          edge.id: edge.withConditions(isClosed: true),
    };
    if (changes.isEmpty) return graph;
    return RoadGraph(
      graph.nodes.values,
      graph.edges.map((edge) => changes[edge.id] ?? edge),
    );
  }
}

DailyOffers generateDay(
  RoadGraph base,
  int day, {
  int contentVersion = 1,
  int seed = 0,
  int capacity = 2,
  int onTime = 0,
  int attempts = 8,
  DeliveryVehicle referenceVehicle = prototypeBicycle,
}) {
  if (day < 1) throw ArgumentError.value(day);
  final district = District.current(day, onTime);
  final open = district.openRoads(base);
  if (day == 1) return DailyOffers(open, prototypeOffers);
  final random = Random(day * 65537 + contentVersion + seed * 1000003);
  final targets = base.nodes.values
      .where(
        (node) =>
            node.kind == RoadNodeKind.delivery &&
            node.id != vipDestination &&
            district.includes(node),
      )
      .toList();
  int pick((int, int) range) =>
      range.$1 + random.nextInt(range.$2 - range.$1 + 1);
  for (var attempt = 0; attempt < attempts; attempt++) {
    final graph = day < 4 ? open : _traffic(open, random);
    final connected = District.values
        .take(district.index + 1)
        .every(
          (area) => graph.canServeDistrict(
            area.name,
            vehicleSpeedKph: prototypeBicycle.speedKph,
            vehicleTag: prototypeBicycle.tag,
          ),
        );
    if (!connected) continue;
    targets.shuffle(random);
    final types = [
      OrderType.standard,
      OrderType.express,
      OrderType.fragile,
      if (capacity >= 3) OrderType.oversized else OrderType.express,
      if (day >= 6)
        if (capacity >= 3) OrderType.express else OrderType.standard,
      if (day >= 10) OrderType.standard,
      if (day >= 16) OrderType.fragile,
      if (day >= 24) OrderType.standard,
    ];
    final orders = <DeliveryOrder>[];
    for (final node in targets.take(types.length)) {
      final type = types[orders.length];
      final range = _ranges[type]!;
      final service = pick(range.service);
      // Standard jobs keep an affordable route available to the stock bike.
      // Other jobs are timed against a stock vehicle the player already owns.
      final vehicle = type == OrderType.standard
          ? prototypeBicycle
          : referenceVehicle;
      final trip = graph.shortestPath(
        graph.depot.id,
        node.id,
        vehicleSpeedKph: vehicle.speedKph,
        vehicleTag: vehicle.tag,
        avoidRough: type == OrderType.fragile,
      );
      if (trip == null) break;
      final arrival = trip.fold<double>(
        service.toDouble(),
        (minutes, edge) => minutes + edge.minutesAt(vehicle.speedKph),
      );
      orders.add(
        DeliveryOrder(
          id: '$contentVersion-$day-${node.id}',
          destinationNodeId: node.id,
          type: type,
          size: min(capacity, pick(range.size)),
          reward: pick(range.reward),
          deadlineMinutes: arrival.ceil() + pick(range.slack),
          serviceMinutes: service,
        ),
      );
    }
    if (day.isEven) _pairRushJobs(graph, orders, referenceVehicle);
    if (orders.length >= 4 &&
        orders.every(
          (order) =>
              order.type != OrderType.fragile ||
              graph.shortestPath(
                    graph.depot.id,
                    order.destinationNodeId,
                    vehicleSpeedKph: 15,
                    vehicleTag: 'bicycle',
                    avoidRough: true,
                  ) !=
                  null,
        ) &&
        orders.any((order) => _profitable(graph, order))) {
      return DailyOffers(graph, orders);
    }
  }
  final safe = <DeliveryOrder>[];
  for (final node in targets) {
    final order = DeliveryOrder(
      id: 'fallback-$day-${node.id}',
      destinationNodeId: node.id,
      type: OrderType.standard,
      size: 1,
      reward: 30,
      deadlineMinutes: 160,
    );
    if (_profitable(open, order)) safe.add(order);
    if (safe.length == 4) break;
  }
  if (safe.isEmpty) {
    throw const FormatException('No feasible delivery from the depot.');
  }
  return DailyOffers(open, safe);
}

bool _profitable(RoadGraph graph, DeliveryOrder order) {
  final plan = planDelivery(
    graph: graph,
    vehicle: prototypeBicycle,
    orders: [order],
    shiftMinutes: prototypeShiftMinutes,
  );
  return plan.canDispatch && plan.onTimeCount == 1 && plan.profit > 0;
}

void _pairRushJobs(
  RoadGraph graph,
  List<DeliveryOrder> orders,
  DeliveryVehicle vehicle,
) {
  final rush = orders
      .where((order) => order.type == OrderType.express)
      .toList();
  if (rush.length != 2 || vehicle.capacity < 2) return;
  DeliveryPlan tryOrder(DeliveryOrder first, DeliveryOrder second) =>
      planDelivery(
        graph: graph,
        vehicle: vehicle,
        orders: [first, second],
        shiftMinutes: prototypeShiftMinutes,
      );
  final forward = tryOrder(rush[0], rush[1]);
  final backward = tryOrder(rush[1], rush[0]);
  if (!forward.canDispatch || !backward.canDispatch) return;
  final faster =
      forward.stops.last.completionMinutes <
          backward.stops.last.completionMinutes
      ? forward
      : backward;
  final slower = identical(faster, forward) ? backward : forward;
  final farDeadline = faster.stops.last.completionMinutes.ceil() + 2;
  final nearDeadline = farDeadline + 2;
  if (slower.stops.last.completionMinutes <= nearDeadline) return;

  // A nearby fast drop fits on the way to the earlier deadline. Reversing
  // the stops leaves a long return leg and misses the nearby contract.
  for (final (stop, deadline) in [
    (faster.stops.first, nearDeadline),
    (faster.stops.last, farDeadline),
  ]) {
    final order = stop.order;
    orders[orders.indexOf(order)] = DeliveryOrder(
      id: order.id,
      destinationNodeId: order.destinationNodeId,
      type: order.type,
      size: order.size,
      reward: order.reward,
      deadlineMinutes: deadline,
      serviceMinutes: order.serviceMinutes,
    );
  }
}

enum _Event { congestion, roadwork, rough }

RoadGraph _traffic(RoadGraph graph, Random random) {
  final roads =
      graph.edges
          .where((edge) => !edge.isClosed && edge.from.compareTo(edge.to) < 0)
          .toList()
        ..shuffle(random);
  final events = _Event.values.toList()..shuffle(random);
  final changed = <String, RoadEdge>{};
  for (final event in events.take(1 + random.nextInt(2))) {
    if (roads.isEmpty) break;
    final road = roads.removeLast();
    final slowdown = event == _Event.congestion
        ? 1.5 + random.nextDouble() * .5
        : 1.0;
    for (final edge in graph.edges.where(
      (edge) =>
          edge.id == road.id || (edge.from == road.to && edge.to == road.from),
    )) {
      changed[edge.id] = edge.withConditions(
        isClosed: edge.isClosed || event == _Event.roadwork,
        isRough: edge.isRough || event == _Event.rough,
        trafficMultiplier: edge.trafficMultiplier * slowdown,
      );
    }
  }
  return RoadGraph(
    graph.nodes.values,
    graph.edges.map((edge) => changed[edge.id] ?? edge),
  );
}
