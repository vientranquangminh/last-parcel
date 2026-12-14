import 'package:equatable/equatable.dart';

import 'road_graph.dart';

enum OrderType { standard, express, fragile, oversized }

class DeliveryOrder extends Equatable {
  const DeliveryOrder({
    required this.id,
    required this.destinationNodeId,
    required this.type,
    required this.size,
    required this.reward,
    required this.deadlineMinutes,
    this.serviceMinutes = 2,
  });

  final String id;
  final String destinationNodeId;
  final OrderType type;
  final int size;
  final int reward;
  final int deadlineMinutes;
  final int serviceMinutes;

  @override
  List<Object> get props => [
    id,
    destinationNodeId,
    type,
    size,
    reward,
    deadlineMinutes,
    serviceMinutes,
  ];
}

class DeliveryVehicle extends Equatable {
  const DeliveryVehicle({
    required this.tag,
    required this.speedKph,
    required this.capacity,
    required this.costPerKm,
  });

  final String tag;
  final double speedKph;
  final int capacity;
  final double costPerKm;

  @override
  List<Object> get props => [tag, speedKph, capacity, costPerKm];
}

/// How a customer feels about when their parcel arrived.
enum CustomerMood { happy, satisfied, angry }

class DeliveryStop extends Equatable {
  const DeliveryStop(this.order, this.completionMinutes);

  final DeliveryOrder order;
  final double completionMinutes;

  static const earlyShare = .6;

  bool get isOnTime => completionMinutes <= order.deadlineMinutes;

  /// Whether the parcel arrived well before its deadline.
  bool get isEarly => completionMinutes <= order.deadlineMinutes * earlyShare;

  /// Returns how the customer feels about this delivery.
  CustomerMood get mood => isEarly
      ? CustomerMood.happy
      : isOnTime
      ? CustomerMood.satisfied
      : CustomerMood.angry;

  /// Returns the coins paid: a tip when early, a refund when late.
  int get earned => switch (mood) {
    CustomerMood.happy => order.reward + order.reward ~/ 5,
    CustomerMood.satisfied => order.reward,
    CustomerMood.angry => -(order.reward ~/ 4),
  };

  @override
  List<Object> get props => [order, completionMinutes];
}

typedef TimedRoadEdge = ({RoadEdge edge, double start, double end});
typedef DeliveryPair = ({String firstId, String secondId, int reward});

enum PlanIssue { empty, overCapacity, unreachable, overtime }

class DeliveryPlan extends Equatable {
  DeliveryPlan({
    this.issue,
    this.load = 0,
    this.returnMinutes = 0,
    this.distanceMeters = 0,
    this.cost = 0,
    this.pairReward = 0,
    List<DeliveryStop> stops = const [],
    List<TimedRoadEdge> segments = const [],
  }) : stops = List.unmodifiable(stops),
       segments = List.unmodifiable(segments);

  final PlanIssue? issue;
  final int load;
  final double returnMinutes;
  final double distanceMeters;
  final int cost;
  final int pairReward;
  final List<DeliveryStop> stops;
  final List<TimedRoadEdge> segments;

  int get onTimeCount => stops.where((stop) => stop.isOnTime).length;
  int get lateCount => stops.length - onTimeCount;
  int get revenue =>
      stops.fold(pairReward, (total, stop) => total + stop.earned);
  int get profit => revenue - cost;
  bool get canDispatch => issue == null;

  @override
  List<Object?> get props => [
    issue,
    load,
    returnMinutes,
    distanceMeters,
    cost,
    pairReward,
    stops,
    segments,
  ];
}

DeliveryPlan planDelivery({
  required RoadGraph graph,
  required DeliveryVehicle vehicle,
  required List<DeliveryOrder> orders,
  required double shiftMinutes,
  DeliveryPair? pair,
}) {
  if (orders.isEmpty) return DeliveryPlan(issue: PlanIssue.empty);
  final load = orders.fold(0, (total, order) => total + order.size);
  if (load > vehicle.capacity) {
    return DeliveryPlan(issue: PlanIssue.overCapacity, load: load);
  }

  var minutes = 0.0;
  var meters = 0.0;
  var from = graph.depot.id;
  var fragileRemaining = orders
      .where((order) => order.type == OrderType.fragile)
      .length;
  final segments = <TimedRoadEdge>[];
  final stops = <DeliveryStop>[];

  for (var index = 0; index <= orders.length; index++) {
    final order = index < orders.length ? orders[index] : null;
    final to = order?.destinationNodeId ?? graph.depot.id;
    final path = graph.shortestPath(
      from,
      to,
      vehicleSpeedKph: vehicle.speedKph,
      vehicleTag: vehicle.tag,
      avoidRough: fragileRemaining > 0,
    );
    if (path == null) {
      return DeliveryPlan(issue: PlanIssue.unreachable, load: load);
    }
    for (final edge in path) {
      final end = minutes + edge.minutesAt(vehicle.speedKph);
      segments.add((edge: edge, start: minutes, end: end));
      minutes = end;
      meters += edge.distanceMeters;
    }
    if (order != null) {
      minutes += order.serviceMinutes;
      stops.add(DeliveryStop(order, minutes));
      if (order.type == OrderType.fragile) fragileRemaining--;
    }
    from = to;
  }

  final overtime = minutes > shiftMinutes;
  final earnsPair =
      !overtime &&
      pair != null &&
      [pair.firstId, pair.secondId].every(
        (id) => stops.any((stop) => stop.order.id == id && stop.isOnTime),
      );
  return DeliveryPlan(
    issue: overtime ? PlanIssue.overtime : null,
    load: load,
    returnMinutes: minutes,
    distanceMeters: meters,
    cost: (meters / 1000 * vehicle.costPerKm).round(),
    pairReward: earnsPair ? pair.reward : 0,
    stops: stops,
    segments: segments,
  );
}
