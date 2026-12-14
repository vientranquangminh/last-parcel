import 'dart:math';

import 'delivery_plan.dart';
import 'delivery_reward.dart';
import 'prototype_day.dart';
import 'road_graph.dart';
import 'shift_challenge.dart';

/// A condition that changes one day's roads and payouts.
enum DayEvent {
  rain(trafficRoads: 1.25, mainRoads: 1.25),
  rushHour(trafficRoads: 1, mainRoads: 1.6),
  marketDay(trafficRoads: 1, mainRoads: 1);

  const DayEvent({required this.trafficRoads, required this.mainRoads});

  static const mainRoadKph = 45.0;

  final double trafficRoads;
  final double mainRoads;

  /// Returns the event of [day], or null on an ordinary day.
  static DayEvent? forDay(int day, {int contentVersion = 1, int seed = 0}) {
    if (day < 4) return null;
    final roll = Random(day * 7919 + contentVersion + seed * 31).nextInt(10);
    return switch (roll) {
      < 2 => rain,
      < 4 => rushHour,
      < 6 => marketDay,
      _ => null,
    };
  }

  /// Returns [graph] with this event's slowdowns applied.
  RoadGraph apply(RoadGraph graph) {
    if (trafficRoads == 1 && mainRoads == 1) return graph;
    return RoadGraph(
      graph.nodes.values,
      graph.edges.map(
        (edge) => RoadEdge(
          id: edge.id,
          from: edge.from,
          to: edge.to,
          distanceMeters: edge.distanceMeters,
          baseSpeedKph: edge.baseSpeedKph,
          allowedVehicleTags: edge.allowedVehicleTags,
          isClosed: edge.isClosed,
          isRough: edge.isRough,
          trafficMultiplier:
              edge.trafficMultiplier *
              (edge.baseSpeedKph >= mainRoadKph ? mainRoads : trafficRoads),
        ),
      ),
    );
  }

  /// Returns whether [edge] is slower than this event alone makes it.
  static bool isJammed(RoadEdge edge, DayEvent? event) {
    final factor = event == null
        ? 1.0
        : edge.baseSpeedKph >= mainRoadKph
        ? event.mainRoads
        : event.trafficRoads;
    return edge.trafficMultiplier > factor + 1e-9;
  }

  /// Returns the reward of an order of [type] on this event's day.
  int reward(OrderType type, int base) => switch ((this, type)) {
    (DayEvent.rain, OrderType.fragile) => (base * 1.4).round(),
    (DayEvent.rushHour, OrderType.express) => (base * 1.5).round(),
    _ => base,
  };
}

class DailyOffers {
  DailyOffers(
    this.graph,
    Iterable<DeliveryOrder> offers, {
    this.pair,
    this.day = 1,
    this.event,
  }) : orders = List.unmodifiable(offers);

  final RoadGraph graph;
  final DayEvent? event;
  final List<DeliveryOrder> orders;
  final DeliveryPair? pair;
  final int day;

  District? get featuredDistrict {
    final first = orders.firstOrNull;
    final node = first == null ? null : graph.nodes[first.destinationNodeId];
    return node == null ? null : District.values.byName(node.districtId);
  }

  late final challenge = ShiftChallenge.forOffers(
    graph,
    orders,
    pair: pair,
    day: day,
  );
}

const _ranges = {
  OrderType.standard: (
    reward: (20, 40),
    slack: (12, 29),
    size: (1, 1),
    service: 2,
  ),
  OrderType.express: (
    reward: (40, 65),
    slack: (4, 11),
    size: (1, 1),
    service: 2,
  ),
  OrderType.fragile: (
    reward: (50, 80),
    slack: (12, 25),
    size: (2, 2),
    service: 4,
  ),
  OrderType.oversized: (
    reward: (75, 130),
    slack: (19, 34),
    size: (3, 5),
    service: 6,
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
  final event = DayEvent.forDay(
    day,
    contentVersion: contentVersion,
    seed: seed,
  );
  final district = District.current(day, onTime);
  final featured =
      District.values[(day - district.firstDay + district.index) %
          (district.index + 1)];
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
  DailyOffers? unpaired;
  for (var attempt = 0; attempt < attempts; attempt++) {
    final dry = day < 4 ? base : _traffic(base, random);
    final graph = event?.apply(dry) ?? dry;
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
      if (event == DayEvent.rushHour) OrderType.express,
      if (event == DayEvent.marketDay) OrderType.standard,
    ];
    final orders = <DeliveryOrder>[];
    final featuredTarget = district.index == 0
        ? null
        : targets.where((node) => node.districtId == featured.name).firstOrNull;
    final orderedTargets = [
      ?featuredTarget,
      for (final node in targets)
        if (node != featuredTarget) node,
    ];
    for (final node in orderedTargets.take(types.length)) {
      final type = types[orders.length];
      final range = _ranges[type]!;
      final path = dry.shortestPath(
        graph.depot.id,
        node.id,
        vehicleSpeedKph: prototypeBicycle.speedKph,
        vehicleTag: prototypeBicycle.tag,
        avoidRough: type == OrderType.fragile,
      );
      if (path == null) break;
      final travel = path.fold<double>(
        0,
        (minutes, edge) => minutes + edge.minutesAt(prototypeBicycle.speedKph),
      );
      orders.add(
        DeliveryOrder(
          id: '$contentVersion-$day-${node.id}',
          destinationNodeId: node.id,
          type: type,
          size: min(capacity, pick(range.size)),
          reward: event?.reward(type, pick(range.reward)) ?? pick(range.reward),
          deadlineMinutes: travel.ceil() + range.service + pick(range.slack),
          serviceMinutes: range.service,
        ),
      );
    }
    if (orders.length == min(targets.length, types.length) &&
        orders.length >= 4 &&
        orders.any((order) => _profitable(graph, order))) {
      final chosen = _choosePair(graph, orders, random);
      final pair = chosen == null || event != DayEvent.marketDay
          ? chosen
          : (
              firstId: chosen.firstId,
              secondId: chosen.secondId,
              reward: chosen.reward * 2,
            );
      if (pair != null) {
        return DailyOffers(graph, orders, pair: pair, day: day, event: event);
      }
      unpaired ??= DailyOffers(graph, orders, day: day, event: event);
    }
  }
  if (unpaired != null) return unpaired;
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
  return DailyOffers(base, safe, day: day);
}

DeliveryPair? _choosePair(
  RoadGraph graph,
  List<DeliveryOrder> orders,
  Random random,
) {
  final small = orders.where((order) => order.size == 1).toList()
    ..sort((a, b) => a.deadlineMinutes.compareTo(b.deadlineMinutes));
  final pairs = <(DeliveryOrder, DeliveryOrder)>[];
  final reverseDeadlinePairs = <(DeliveryOrder, DeliveryOrder)>[];
  for (var first = 0; first < small.length; first++) {
    for (var second = first + 1; second < small.length; second++) {
      final a = small[first];
      final b = small[second];
      final chronological = _bothOnTime(graph, [a, b]);
      if (chronological) {
        pairs.add((a, b));
      } else if (_bothOnTime(graph, [b, a])) {
        reverseDeadlinePairs.add((a, b));
      }
    }
  }
  final candidates = reverseDeadlinePairs.isEmpty
      ? pairs
      : reverseDeadlinePairs;
  if (candidates.isEmpty) return null;
  final (first, second) = candidates[random.nextInt(candidates.length)];
  return (
    firstId: first.id,
    secondId: second.id,
    reward: 20 + random.nextInt(11),
  );
}

bool _bothOnTime(RoadGraph graph, List<DeliveryOrder> orders) {
  final plan = planDelivery(
    graph: graph,
    vehicle: prototypeBicycle,
    orders: orders,
    shiftMinutes: prototypeShiftMinutes,
  );
  return plan.canDispatch && plan.onTimeCount == orders.length;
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
