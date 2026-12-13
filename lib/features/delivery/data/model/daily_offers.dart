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
  OrderType.standard: (reward: (20, 40), deadline: (90, 160), size: (1, 1)),
  OrderType.express: (reward: (40, 65), deadline: (30, 75), size: (1, 1)),
  OrderType.fragile: (reward: (50, 80), deadline: (80, 130), size: (2, 2)),
  OrderType.oversized: (reward: (75, 130), deadline: (100, 170), size: (3, 5)),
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
}

DailyOffers generateDay(
  RoadGraph base,
  int day, {
  int contentVersion = 1,
  int seed = 0,
  int capacity = 2,
  int onTime = 0,
  int attempts = 8,
}) {
  if (day < 1) throw ArgumentError.value(day);
  if (day == 1) return DailyOffers(base, prototypeOffers);
  final random = Random(day * 65537 + contentVersion + seed * 1000003);
  final district = District.current(day, onTime);
  final targets = base.nodes.values
      .where(
        (node) =>
            node.kind == RoadNodeKind.delivery &&
            node.id != vipDestination &&
            District.values.byName(node.districtId).index <= district.index,
      )
      .toList();
  int pick((int, int) range) =>
      range.$1 + random.nextInt(range.$2 - range.$1 + 1);
  for (var attempt = 0; attempt < attempts; attempt++) {
    final graph = day < 4 ? base : _traffic(base, random);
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
      if (capacity >= 3) OrderType.oversized else OrderType.standard,
      if (day >= 6) OrderType.express,
      if (day >= 10) OrderType.standard,
      if (day >= 16) OrderType.fragile,
      if (day >= 24) OrderType.standard,
    ];
    final orders = <DeliveryOrder>[];
    for (final node in targets.take(types.length)) {
      final type = types[orders.length];
      final range = _ranges[type]!;
      orders.add(
        DeliveryOrder(
          id: '$contentVersion-$day-${node.id}',
          destinationNodeId: node.id,
          type: type,
          size: min(capacity, pick(range.size)),
          reward: pick(range.reward),
          deadlineMinutes: pick(range.deadline),
        ),
      );
    }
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
    if (_profitable(base, order)) safe.add(order);
    if (safe.length == 4) break;
  }
  if (safe.isEmpty) {
    throw const FormatException('No feasible delivery from the depot.');
  }
  return DailyOffers(base, safe);
}

bool _profitable(RoadGraph graph, DeliveryOrder order) {
  final plan = planDelivery(
    graph: graph,
    vehicle: prototypeBicycle,
    orders: [order],
    shiftMinutes: prototypeShiftMinutes,
  );
  return plan.canDispatch && plan.profit > 0;
}

enum _Event { congestion, roadwork, rough }

RoadGraph _traffic(RoadGraph graph, Random random) {
  final roads =
      graph.edges.where((edge) => edge.from.compareTo(edge.to) < 0).toList()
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
      changed[edge.id] = RoadEdge(
        id: edge.id,
        from: edge.from,
        to: edge.to,
        distanceMeters: edge.distanceMeters,
        baseSpeedKph: edge.baseSpeedKph,
        allowedVehicleTags: edge.allowedVehicleTags,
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
