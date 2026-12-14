import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import 'delivery_plan.dart';
import 'road_graph.dart';

/// How much faster the city moves in a real-time shift than in the planner.
const rushTravelScale = .4;

/// Returns the minutes [vehicle] takes to drive [edge] in a real-time shift.
double rushMinutes(RoadEdge edge, DeliveryVehicle vehicle) =>
    edge.minutesAt(vehicle.speedKph) * rushTravelScale;

/// The city a rush level is played in.
enum RushMap { homeTown, harbor, oldTown }

/// One real-time shift: how long it lasts, how busy it gets and its star goals.
class RushLevel extends Equatable {
  const RushLevel({
    required this.id,
    this.map = RushMap.homeTown,
    required this.seed,
    required this.shiftMinutes,
    required this.orderEvery,
    required this.roadblocks,
    required this.expressShare,
    required this.stars,
  });

  final String id;
  final RushMap map;
  final int seed;
  final double shiftMinutes;
  final double orderEvery;
  final int roadblocks;
  final double expressShare;
  final List<int> stars;

  static const all = [
    RushLevel(
      id: 'rush-1',
      seed: 101,
      shiftMinutes: 60,
      orderEvery: 5,
      roadblocks: 1,
      expressShare: 0,
      stars: [60, 110, 150],
    ),
    RushLevel(
      id: 'rush-2',
      seed: 202,
      shiftMinutes: 70,
      orderEvery: 4,
      roadblocks: 2,
      expressShare: .25,
      stars: [70, 140, 190],
    ),
    RushLevel(
      id: 'rush-3',
      seed: 303,
      shiftMinutes: 80,
      orderEvery: 3.2,
      roadblocks: 3,
      expressShare: .4,
      stars: [50, 110, 170],
    ),
    RushLevel(
      id: 'rush-4',
      map: RushMap.harbor,
      seed: 404,
      shiftMinutes: 70,
      orderEvery: 4.5,
      roadblocks: 2,
      expressShare: .2,
      stars: [60, 120, 180],
    ),
    RushLevel(
      id: 'rush-5',
      map: RushMap.harbor,
      seed: 505,
      shiftMinutes: 80,
      orderEvery: 3.5,
      roadblocks: 3,
      expressShare: .35,
      stars: [60, 130, 200],
    ),
    RushLevel(
      id: 'rush-6',
      map: RushMap.oldTown,
      seed: 606,
      shiftMinutes: 70,
      orderEvery: 4,
      roadblocks: 2,
      expressShare: .25,
      stars: [60, 120, 180],
    ),
    RushLevel(
      id: 'rush-7',
      map: RushMap.oldTown,
      seed: 707,
      shiftMinutes: 85,
      orderEvery: 3,
      roadblocks: 4,
      expressShare: .4,
      stars: [60, 130, 200],
    ),
  ];

  static final tour = List<RushLevel>.unmodifiable(
    [0, 3, 5, 1, 4, 2, 6].map((index) => all[index]),
  );

  RushLevel? get nextInTour {
    final index = tour.indexOf(this);
    return index >= 0 && index + 1 < tour.length ? tour[index + 1] : null;
  }

  /// Returns how many stars [score] earns.
  int starsFor(int score) => stars.where((goal) => score >= goal).length;

  @override
  List<Object> get props => [
    id,
    map,
    seed,
    shiftMinutes,
    orderEvery,
    roadblocks,
    expressShare,
    stars,
  ];
}

/// A parcel in a real-time shift, timed from the moment its order appeared.
class RushParcel extends Equatable {
  const RushParcel(this.order, this.spawnAt);

  final DeliveryOrder order;
  final double spawnAt;

  static const offerMinutes = 9.0;

  double get dueAt => spawnAt + order.deadlineMinutes;
  double get expiresAt => spawnAt + offerMinutes;

  @override
  List<Object> get props => [order, spawnAt];
}

/// A road that closes for part of a shift.
class RushRoadblock extends Equatable {
  const RushRoadblock(this.from, this.to, this.start, this.end);

  final String from;
  final String to;
  final double start;
  final double end;

  /// Whether [edge] is this road in either direction.
  bool covers(RoadEdge edge) =>
      (edge.from == from && edge.to == to) ||
      (edge.from == to && edge.to == from);

  /// Whether the road is closed at [minute].
  bool activeAt(double minute) => minute >= start && minute < end;

  @override
  List<Object> get props => [from, to, start, end];
}

/// A delivery made during a shift, at minute [at].
class RushDelivery extends Equatable {
  const RushDelivery(this.parcel, this.at);

  final RushParcel parcel;
  final double at;

  DeliveryStop get stop => DeliveryStop(parcel.order, at - parcel.spawnAt);

  @override
  List<Object> get props => [parcel, at];
}

/// The orders and roadblocks a level brings, decided before the shift starts.
class RushSchedule {
  RushSchedule(this.parcels, this.roadblocks);

  final List<RushParcel> parcels;
  final List<RushRoadblock> roadblocks;
}

/// Returns the orders and roadblocks of [level] on [graph] for [vehicle].
RushSchedule scheduleRush(
  RushLevel level,
  RoadGraph graph,
  DeliveryVehicle vehicle,
) {
  final random = math.Random(level.seed);
  final targets =
      graph.nodes.values
          .where((node) => node.kind == RoadNodeKind.delivery)
          .toList()
        ..sort((a, b) => a.id.compareTo(b.id));
  List<RoadEdge> path(String to) =>
      graph.shortestPath(
        graph.depot.id,
        to,
        vehicleSpeedKph: vehicle.speedKph,
        vehicleTag: vehicle.tag,
      ) ??
      const [];
  final parcels = <RushParcel>[];
  var minute = 1.0;
  var index = 0;
  while (minute < level.shiftMinutes - 12) {
    final target = targets[random.nextInt(targets.length)];
    final express = random.nextDouble() < level.expressShare;
    final roads = path(target.id);
    final trip = roads.fold(
      0.0,
      (total, edge) => total + rushMinutes(edge, vehicle),
    );
    final kilometers =
        roads.fold(0.0, (total, edge) => total + edge.distanceMeters) / 1000;
    final window = express ? trip * 1.5 + 14 : trip * 2 + 26;
    final reward = ((kilometers * 2.5 + 8) * (express ? 1.6 : 1)).round();
    parcels.add(
      RushParcel(
        DeliveryOrder(
          id: 'rush-${index++}',
          destinationNodeId: target.id,
          type: express ? OrderType.express : OrderType.standard,
          size: 1,
          reward: reward,
          deadlineMinutes: window.round(),
          serviceMinutes: 1,
        ),
        minute,
      ),
    );
    minute += level.orderEvery * (.6 + random.nextDouble() * .8);
  }
  final roads =
      graph.edges.where((edge) => edge.from.compareTo(edge.to) < 0).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
  final roadblocks = <RushRoadblock>[];
  for (var attempt = 0; roadblocks.length < level.roadblocks; attempt++) {
    if (attempt > 200) break;
    final road = roads[random.nextInt(roads.length)];
    final start = level.shiftMinutes * (.15 + random.nextDouble() * .5);
    final block = RushRoadblock(
      road.from,
      road.to,
      start,
      start + 15 + random.nextDouble() * 15,
    );
    final closed = _closedGraph(graph, [...roadblocks, block]);
    final connected = targets.every(
      (node) =>
          closed.shortestPath(
            graph.depot.id,
            node.id,
            vehicleSpeedKph: vehicle.speedKph,
            vehicleTag: vehicle.tag,
          ) !=
          null,
    );
    if (connected && !roadblocks.any((other) => other.covers(road))) {
      roadblocks.add(block);
    }
  }
  return RushSchedule(parcels, roadblocks);
}

RoadGraph _closedGraph(RoadGraph graph, Iterable<RushRoadblock> blocks) =>
    graph.withEdges([
      for (final edge in graph.edges)
        blocks.any((block) => block.covers(edge))
            ? RoadEdge(
                id: edge.id,
                from: edge.from,
                to: edge.to,
                distanceMeters: edge.distanceMeters,
                baseSpeedKph: edge.baseSpeedKph,
                trafficMultiplier: edge.trafficMultiplier,
                isClosed: true,
                isRough: edge.isRough,
                allowedVehicleTags: edge.allowedVehicleTags,
              )
            : edge,
    ]);

/// A real-time shift: orders appear, the courier drives and roads close.
class RushShift extends Equatable {
  RushShift._({
    required this.level,
    required this.base,
    required this.vehicle,
    required this.schedule,
    required this.now,
    required this.node,
    required this.edge,
    required this.busyUntil,
    required this.returning,
    required this.going,
    required List<RushParcel> offers,
    required List<RushParcel> waiting,
    required List<RushParcel> loaded,
    required List<RushDelivery> delivered,
    required this.missed,
    required this.cost,
  }) : offers = List.unmodifiable(offers),
       waiting = List.unmodifiable(waiting),
       loaded = List.unmodifiable(loaded),
       delivered = List.unmodifiable(delivered);

  /// Starts [level] on [base] with [vehicle] parked at the depot.
  factory RushShift.start(
    RushLevel level,
    RoadGraph base,
    DeliveryVehicle vehicle,
  ) => RushShift._(
    level: level,
    base: base,
    vehicle: vehicle,
    schedule: scheduleRush(level, base, vehicle),
    now: 0,
    node: base.depot.id,
    edge: null,
    busyUntil: 0,
    returning: false,
    going: false,
    offers: const [],
    waiting: const [],
    loaded: const [],
    delivered: const [],
    missed: 0,
    cost: 0,
  );

  final RushLevel level;
  final RoadGraph base;
  final DeliveryVehicle vehicle;
  final RushSchedule schedule;
  final double now;
  final String node;
  final TimedRoadEdge? edge;
  final double busyUntil;
  final bool returning;
  final bool going;
  final List<RushParcel> offers;
  final List<RushParcel> waiting;
  final List<RushParcel> loaded;
  final List<RushDelivery> delivered;
  final int missed;
  final int cost;

  bool get isOver => now >= level.shiftMinutes;
  double get minutesLeft => math.max(0, level.shiftMinutes - now);

  /// Returns the roads closed right now.
  List<RushRoadblock> get activeRoadblocks => [
    for (final block in schedule.roadblocks)
      if (block.activeAt(now)) block,
  ];

  /// Returns the roads as they are now, with today's closures.
  RoadGraph get graph {
    final blocks = activeRoadblocks;
    return blocks.isEmpty ? base : _closedGraph(base, blocks);
  }

  /// Returns the parcels still owed when the shift ends.
  List<RushParcel> get undelivered => [...waiting, ...loaded];

  /// Returns the coins refunded for parcels never delivered.
  int get unfinishedPenalty => isOver
      ? undelivered.fold(0, (total, parcel) => total + parcel.order.reward ~/ 4)
      : 0;

  /// Returns the shift's coins so far.
  int get score =>
      delivered.fold(0, (total, delivery) => total + delivery.stop.earned) -
      cost -
      unfinishedPenalty;

  int get stars => isOver ? level.starsFor(score) : 0;

  /// Returns where the courier is heading next.
  String? get target {
    if (returning) return base.depot.id;
    if (isParked && !going && !isFull) return null;
    if (loaded.isNotEmpty) return loaded.first.order.destinationNodeId;
    if (waiting.isNotEmpty || node != base.depot.id) return base.depot.id;
    return null;
  }

  /// Whether the courier is standing at the depot.
  bool get isParked => node == base.depot.id && edge == null;

  /// Returns the space taken on the vehicle.
  int get load => loaded.fold(0, (total, parcel) => total + parcel.order.size);

  bool get isFull => load >= vehicle.capacity;

  /// Whether the courier waits at the depot for the player to send it.
  bool get canDispatch => isParked && !going && loaded.isNotEmpty && !isOver;

  /// Returns the courier's current road and the rest of its way to [target].
  List<TimedRoadEdge> get route {
    final current = edge;
    final from = current?.edge.to ?? node;
    var minute = current?.end ?? math.max(now, busyUntil);
    final goal = target;
    final path = goal == null || goal == from
        ? const <RoadEdge>[]
        : graph.shortestPath(
                from,
                goal,
                vehicleSpeedKph: vehicle.speedKph,
                vehicleTag: vehicle.tag,
              ) ??
              const <RoadEdge>[];
    return [
      ?current,
      for (final road in path)
        (edge: road, start: minute, end: minute += rushMinutes(road, vehicle)),
    ];
  }

  /// Takes the offered order [id] into the depot queue.
  RushShift accept(String id) {
    final parcel = offers.where((offer) => offer.order.id == id).firstOrNull;
    if (parcel == null || isOver) return this;
    return _copy(
      offers: [...offers]..remove(parcel),
      waiting: [...waiting, parcel],
    );
  }

  /// Sends the courier to the loaded parcel [id] next.
  RushShift prioritize(String id) {
    final parcel = loaded.where((item) => item.order.id == id).firstOrNull;
    if (parcel == null || isOver) return this;
    return _copy(
      loaded: [parcel, ...loaded.where((item) => item != parcel)],
      returning: false,
    );
  }

  /// Sends the courier out from the depot with what it has loaded.
  RushShift dispatch() => canDispatch ? _copy(going: true) : this;

  /// Sends the courier back to the depot before its next delivery.
  RushShift returnToDepot() => isOver || (node == base.depot.id && edge == null)
      ? this
      : _copy(returning: true);

  /// Runs the shift forward by [minutes].
  RushShift advance(double minutes) {
    var shift = this;
    final until = math.min(now + minutes, level.shiftMinutes);
    for (var guard = 0; guard < 10000 && shift.now < until; guard++) {
      shift = shift._step(until);
    }
    return shift;
  }

  RushShift _step(double until) {
    final next = <double>[
      until,
      for (final parcel in schedule.parcels)
        if (parcel.spawnAt > now) parcel.spawnAt,
      for (final offer in offers) offer.expiresAt,
      for (final block in schedule.roadblocks) ...[block.start, block.end],
      if (edge case final current?) current.end,
      if (busyUntil > now) busyUntil,
    ].where((minute) => minute > now).reduce(math.min);
    var shift = _copy(
      now: next,
      offers: [
        ...offers.where((offer) => offer.expiresAt > next),
        for (final parcel in schedule.parcels)
          if (parcel.spawnAt > now && parcel.spawnAt <= next) parcel,
      ],
      missed: missed + offers.where((offer) => offer.expiresAt <= next).length,
    );
    if (shift.edge case final current? when current.end <= next) {
      shift = shift._arrive(current.edge.to);
    }
    if (shift.edge == null && shift.busyUntil <= next && !shift.isOver) {
      shift = shift._depart();
    }
    return shift;
  }

  RushShift _arrive(String at) {
    final drops = loaded
        .where((parcel) => parcel.order.destinationNodeId == at)
        .toList();
    final busy = drops.isEmpty ? now : now + drops.first.order.serviceMinutes;
    return _copy(
      node: at,
      clearEdge: true,
      busyUntil: busy,
      loaded: loaded.where((parcel) => !drops.contains(parcel)).toList(),
      delivered: [
        ...delivered,
        for (final parcel in drops) RushDelivery(parcel, now),
      ],
      returning: returning && at != base.depot.id,
      going: going && at != base.depot.id,
    );
  }

  RushShift _depart() {
    if (node == base.depot.id && waiting.isNotEmpty) {
      final taken = <RushParcel>[];
      var space = vehicle.capacity - load;
      for (final parcel in waiting) {
        if (parcel.order.size <= space) {
          taken.add(parcel);
          space -= parcel.order.size;
        }
      }
      if (taken.isNotEmpty) {
        return _copy(
          waiting: waiting.where((parcel) => !taken.contains(parcel)).toList(),
          loaded: [...loaded, ...taken]
            ..sort((a, b) => a.dueAt.compareTo(b.dueAt)),
          busyUntil: now + 1,
          returning: false,
        );
      }
    }
    final path = route;
    if (path.isEmpty) return this;
    final first = path.first;
    final road = (
      edge: first.edge,
      start: now,
      end: now + first.end - first.start,
    );
    return _copy(edge: road, cost: cost + _tripCost(road.edge));
  }

  int _tripCost(RoadEdge road) =>
      (road.distanceMeters / 1000 * vehicle.costPerKm).round();

  RushShift _copy({
    double? now,
    String? node,
    TimedRoadEdge? edge,
    bool clearEdge = false,
    double? busyUntil,
    bool? returning,
    bool? going,
    List<RushParcel>? offers,
    List<RushParcel>? waiting,
    List<RushParcel>? loaded,
    List<RushDelivery>? delivered,
    int? missed,
    int? cost,
  }) => RushShift._(
    level: level,
    base: base,
    vehicle: vehicle,
    schedule: schedule,
    now: now ?? this.now,
    node: node ?? this.node,
    edge: clearEdge ? null : edge ?? this.edge,
    busyUntil: busyUntil ?? this.busyUntil,
    returning: returning ?? this.returning,
    going: going ?? this.going,
    offers: offers ?? this.offers,
    waiting: waiting ?? this.waiting,
    loaded: loaded ?? this.loaded,
    delivered: delivered ?? this.delivered,
    missed: missed ?? this.missed,
    cost: cost ?? this.cost,
  );

  @override
  List<Object?> get props => [
    level,
    now,
    node,
    edge,
    busyUntil,
    returning,
    going,
    offers,
    waiting,
    loaded,
    delivered,
    missed,
    cost,
  ];
}
