import 'dart:math' as math;

import 'road_graph.dart';

enum TrialPlace { bakery, market, florist, clinic, factory, pier }

typedef TrialPoint = ({int x, int y});
typedef TrialStreet = ({String from, String to, bool rough});

const trialDepot = 'depot';
const _speed = 36.0;
const _roughSpeed = 27.0;
const _metersPerMapUnit = 4.0;

TrialPoint _point(int x, int y) => (x: x, y: y);

TrialStreet _street(String from, String to, {bool rough = false}) =>
    (from: from, to: to, rough: rough);

double trialSeconds(RoadEdge edge) => edge.minutesAt(_speed) * 60;

/// What John drives in a level: each has its own speed and load.
enum TrialVehicle {
  rentedScooter(speed: .88, capacity: 2),
  scooter(speed: 1, capacity: 2),
  van(speed: .97, capacity: 3),
  truck(speed: .93, capacity: 4);

  const TrialVehicle({required this.speed, required this.capacity});

  final double speed;
  final int capacity;

  /// Seconds this vehicle needs to drive [edge].
  double secondsOn(RoadEdge edge) => trialSeconds(edge) / speed;
}

double _streetLength(TrialPoint from, TrialPoint to) {
  final x = to.x - from.x;
  final y = to.y - from.y;
  return math.sqrt(x * x + y * y);
}

class TrialParcel {
  const TrialParcel(
    this.place,
    this.deadline, {
    this.fragile = false,
    this.opensAt = 0,
    this.pickupAt = 0,
    this.slots = 1,
  });

  final TrialPlace place;
  final int deadline;
  final bool fragile;
  final int opensAt;
  final int pickupAt;
  final int slots;
  String get id => place.name;

  TrialParcel withDeadline(int deadline, {int? opensAt}) => TrialParcel(
    place,
    deadline,
    fragile: fragile,
    opensAt: opensAt ?? this.opensAt,
    pickupAt: pickupAt,
    slots: slots,
  );
}

class TrialGate {
  const TrialGate(this.from, this.to, this.closesAt, this.opensAt);

  final String from;
  final String to;
  final int closesAt;
  final int opensAt;

  bool blocks(double now) => now >= closesAt && now < opensAt;
  bool matches(RoadEdge edge) =>
      (edge.from == from && edge.to == to) ||
      (edge.from == to && edge.to == from);
}

enum TrialHazardKind { rain, flood, storm, quake, heat }

/// Weather or disaster rules a story level is played under.
class TrialHazard {
  const TrialHazard(this.kind, {this.soakAfter, this.protected = false});

  final TrialHazardKind kind;
  final int? soakAfter;
  final bool protected;
}

class TrialIsland {
  const TrialIsland(this.x, this.y, this.width, this.height, this.lots);

  final int x;
  final int y;
  final int width;
  final int height;
  final List<(int, int)> lots;
}

class DeliveryTrial {
  DeliveryTrial({
    required this.number,
    required this.seconds,
    required this.parcels,
    required this.goals,
    required this.points,
    required this.streets,
    required this.buildings,
    required this.islands,
    this.gate,
    this.depotSite,
    this.closures = const [],
    this.hazard,
    this.vehicle = TrialVehicle.scooter,
  }) {
    final edges = [
      for (final street in streets)
        for (final (from, to) in [
          (street.from, street.to),
          (street.to, street.from),
        ])
          RoadEdge(
            id: '$from-$to',
            from: from,
            to: to,
            distanceMeters:
                _streetLength(points[from]!, points[to]!) * _metersPerMapUnit,
            baseSpeedKph: street.rough ? _roughSpeed : _speed,
            isRough: street.rough,
          ),
    ];
    graph = RoadGraph([
      for (final MapEntry(key: id, value: point) in points.entries)
        RoadNode(
          id,
          (point.x + 20) / 40,
          (point.y + 15) / 30,
          'residential',
          id == trialDepot
              ? RoadNodeKind.depot
              : parcels.any((parcel) => parcel.id == id)
              ? RoadNodeKind.delivery
              : RoadNodeKind.junction,
        ),
    ], edges);
    _edges = edges;
  }

  DeliveryTrial copyWith({
    int? seconds,
    List<TrialParcel>? parcels,
    List<int>? goals,
    TrialVehicle? vehicle,
    TrialHazard? hazard,
    List<TrialGate>? closures,
  }) => DeliveryTrial(
    number: number,
    seconds: seconds ?? this.seconds,
    parcels: parcels ?? this.parcels,
    goals: goals ?? this.goals,
    points: points,
    streets: streets,
    buildings: buildings,
    islands: islands,
    gate: gate,
    depotSite: depotSite,
    closures: closures ?? this.closures,
    hazard: hazard ?? this.hazard,
    vehicle: vehicle ?? this.vehicle,
  );

  final int number;
  final int seconds;
  final List<TrialParcel> parcels;
  final List<int> goals;
  final Map<String, TrialPoint> points;
  final List<TrialStreet> streets;
  final Map<TrialPlace, TrialPoint> buildings;
  final List<TrialIsland> islands;
  final TrialGate? gate;
  final TrialPoint? depotSite;
  final List<TrialGate> closures;
  final TrialHazard? hazard;
  final TrialVehicle vehicle;
  bool get supportsDrawing => number == 3 || number == 6;
  late final RoadGraph graph;
  late final List<RoadEdge> _edges;
  final _blockedGraphs = <String, RoadGraph>{};

  /// The gate and hazard closures that block traffic at [now].
  List<TrialGate> blockedAt(double now) => [
    if (gate case final closure? when closure.blocks(now)) closure,
    for (final closure in closures)
      if (closure.blocks(now)) closure,
  ];

  /// Whether [edge] is closed by the gate or a hazard at [now].
  bool isBlocked(RoadEdge edge, double now) =>
      blockedAt(now).any((closure) => closure.matches(edge));

  bool get gateIsBridge {
    final closure = gate;
    return closure != null &&
        districtOf(closure.from) != districtOf(closure.to);
  }

  bool get requiresEveryParcel => goals.first == parcels.length;

  int starsFor(int onTime) => goals.where((goal) => onTime >= goal).length;

  List<RoadEdge> path(
    String from,
    String to,
    double now, {
    required bool safe,
  }) {
    final blocked = blockedAt(now);
    final roads = blocked.isEmpty
        ? graph
        : _blockedGraphs.putIfAbsent(
            blocked.map((closure) => '${closure.from}-${closure.to}').join(),
            () => graph.withEdges(
              _edges.where(
                (edge) => !blocked.any((closure) => closure.matches(edge)),
              ),
            ),
          );
    return roads.shortestPath(
          from,
          to,
          vehicleSpeedKph: _speed,
          vehicleTag: 'van',
          avoidRough: safe,
        ) ??
        const [];
  }

  int districtOf(String id) {
    final point = points[id]!;
    return islands.indexWhere(
      (island) =>
          (point.x - island.x).abs() * 2 <= island.width &&
          (point.y - island.y).abs() * 2 <= island.height,
    );
  }

  static final levels = [
    DeliveryTrial(
      number: 1,
      seconds: 28,
      parcels: const [TrialParcel(TrialPlace.bakery, 20)],
      goals: const [1, 1, 1],
      points: {
        trialDepot: _point(-9, 3),
        'corner': _point(0, 3),
        'bakery': _point(0, -4),
        'east': _point(8, 3),
      },
      buildings: {TrialPlace.bakery: _point(4, -4)},
      streets: [
        _street(trialDepot, 'corner'),
        _street('corner', 'bakery'),
        _street('corner', 'east'),
      ],
      islands: const [
        TrialIsland(0, 0, 24, 14, [(-5, -3), (8, -2), (5, 6)]),
      ],
    ),
    DeliveryTrial(
      number: 2,
      seconds: 45,
      parcels: const [
        TrialParcel(TrialPlace.bakery, 18),
        TrialParcel(TrialPlace.market, 16, opensAt: 12),
        TrialParcel(TrialPlace.florist, 41, slots: 2),
      ],
      goals: const [3, 3, 3],
      points: {
        trialDepot: _point(-10, 4),
        'corner': _point(-1, 4),
        'market': _point(8, 4),
        'bakery': _point(-1, -4),
        'florist': _point(8, -4),
      },
      buildings: {
        TrialPlace.bakery: _point(-4, -4),
        TrialPlace.market: _point(11, 4),
        TrialPlace.florist: _point(8, -6),
      },
      streets: [
        _street(trialDepot, 'corner'),
        _street('corner', 'market'),
        _street('corner', 'bakery'),
        _street('market', 'florist'),
        _street('bakery', 'florist'),
      ],
      islands: const [
        TrialIsland(0, 0, 26, 16, [(1, 0), (5, 0), (-5, 0)]),
      ],
    ),
    DeliveryTrial(
      number: 3,
      seconds: 55,
      parcels: const [
        TrialParcel(TrialPlace.market, 19),
        TrialParcel(TrialPlace.bakery, 43),
        TrialParcel(TrialPlace.clinic, 18, opensAt: 8),
      ],
      goals: const [3, 3, 3],
      points: {
        trialDepot: _point(-8, 0),
        'market': _point(8, 0),
        'bakery': _point(8, -5),
        'clinic': _point(-8, -5),
        'westBank': _point(-8, 5),
        'eastBank': _point(8, 5),
      },
      buildings: {
        TrialPlace.market: _point(11, 0),
        TrialPlace.bakery: _point(11, -5),
        TrialPlace.clinic: _point(-11, -5),
      },
      streets: [
        _street(trialDepot, 'market'),
        _street(trialDepot, 'clinic'),
        _street('market', 'bakery'),
        _street(trialDepot, 'westBank'),
        _street('westBank', 'eastBank'),
        _street('eastBank', 'market'),
      ],
      islands: const [
        TrialIsland(-9, 0, 10, 16, [(-11, -1), (-11, 4)]),
        TrialIsland(9, 0, 10, 16, [(11, 4)]),
      ],
      gate: const TrialGate(trialDepot, 'market', 9, 31),
    ),
    DeliveryTrial(
      number: 4,
      seconds: 52,
      parcels: const [
        TrialParcel(TrialPlace.florist, 43, fragile: true),
        TrialParcel(TrialPlace.factory, 18, opensAt: 14),
        TrialParcel(TrialPlace.clinic, 24),
      ],
      goals: const [3, 3, 3],
      points: {
        trialDepot: _point(-10, 4),
        'yard': _point(-3, 4),
        'factory': _point(9, 4),
        'clinic': _point(-10, -4),
        'turn': _point(-3, -4),
        'florist': _point(9, -4),
      },
      buildings: {
        TrialPlace.florist: _point(11, -4),
        TrialPlace.factory: _point(11, 4),
        TrialPlace.clinic: _point(-7, -4),
      },
      streets: [
        _street(trialDepot, 'yard'),
        _street('yard', 'factory', rough: true),
        _street('yard', 'turn'),
        _street('turn', 'florist'),
        _street('florist', 'factory'),
        _street(trialDepot, 'clinic'),
        _street('clinic', 'turn'),
      ],
      islands: const [
        TrialIsland(0, 0, 27, 16, [(-8, 0), (1, 0), (6, 0)]),
      ],
    ),
    DeliveryTrial(
      number: 5,
      seconds: 62,
      parcels: const [
        TrialParcel(TrialPlace.pier, 12),
        TrialParcel(TrialPlace.florist, 17, fragile: true),
        TrialParcel(TrialPlace.market, 43),
        TrialParcel(TrialPlace.clinic, 41, opensAt: 39),
      ],
      goals: const [4, 4, 4],
      points: {
        trialDepot: _point(-8, 0),
        'pier': _point(5, 0),
        'eastJunction': _point(8, 0),
        'florist': _point(8, -6),
        'market': _point(-8, -6),
        'clinic': _point(-8, 6),
        'eastBank': _point(8, 6),
        'eastLane': _point(12, 6),
        'eastNorth': _point(12, -6),
      },
      buildings: {
        TrialPlace.pier: _point(5, 3),
        TrialPlace.florist: _point(5, -6),
        TrialPlace.market: _point(-11, -6),
        TrialPlace.clinic: _point(-11, 6),
      },
      streets: [
        _street(trialDepot, 'pier'),
        _street('pier', 'eastJunction'),
        _street('eastJunction', 'florist'),
        _street(trialDepot, 'market'),
        _street(trialDepot, 'clinic'),
        _street('clinic', 'eastBank'),
        _street('eastBank', 'eastJunction', rough: true),
        _street('eastBank', 'eastLane'),
        _street('eastLane', 'eastNorth'),
        _street('eastNorth', 'florist'),
      ],
      islands: const [
        TrialIsland(-9, 0, 10, 18, [(-11, -1), (-11, 3)]),
        TrialIsland(9, 0, 12, 18, [(10, -2), (10, 3)]),
      ],
      gate: const TrialGate(trialDepot, 'pier', 11, 35),
    ),
    DeliveryTrial(
      number: 6,
      seconds: 84,
      parcels: const [
        TrialParcel(TrialPlace.factory, 12),
        TrialParcel(TrialPlace.clinic, 52),
        TrialParcel(TrialPlace.bakery, 54),
        TrialParcel(TrialPlace.market, 80, opensAt: 40),
        TrialParcel(TrialPlace.florist, 49, fragile: true),
      ],
      goals: const [5, 5, 5],
      points: {
        trialDepot: _point(-10, 4),
        'yard': _point(-3, 4),
        'factory': _point(9, 4),
        'clinic': _point(-10, -3),
        'turn': _point(-3, -3),
        'florist': _point(9, -3),
        'bakery': _point(-3, -9),
        'market': _point(9, -9),
      },
      buildings: {
        TrialPlace.factory: _point(12, 4),
        TrialPlace.clinic: _point(-7, -3),
        TrialPlace.bakery: _point(-6, -9),
        TrialPlace.market: _point(12, -9),
        TrialPlace.florist: _point(12, -3),
      },
      streets: [
        _street(trialDepot, 'yard'),
        _street('yard', 'factory', rough: true),
        _street('yard', 'turn'),
        _street('turn', 'florist'),
        _street('florist', 'factory'),
        _street(trialDepot, 'clinic'),
        _street('clinic', 'turn'),
        _street('turn', 'bakery'),
        _street('florist', 'market'),
        _street('bakery', 'market'),
      ],
      islands: const [
        TrialIsland(0, -2, 28, 20, [(-6, 0), (2, -6), (5, 0)]),
      ],
      gate: const TrialGate('turn', 'florist', 22, 46),
    ),
    DeliveryTrial(
      number: 7,
      seconds: 34,
      parcels: const [
        TrialParcel(TrialPlace.pier, 18, opensAt: 15),
        TrialParcel(TrialPlace.market, 22),
      ],
      goals: const [2, 2, 2],
      points: {
        trialDepot: _point(0, 0),
        'pier': _point(15, 0),
        'market': _point(-10, 0),
      },
      buildings: {
        TrialPlace.pier: _point(15, 3),
        TrialPlace.market: _point(-10, -3),
      },
      streets: [_street(trialDepot, 'pier'), _street(trialDepot, 'market')],
      islands: const [
        TrialIsland(2, 0, 34, 14, [(-4, 4), (7, -4)]),
      ],
    ),
    DeliveryTrial(
      number: 8,
      seconds: 38,
      parcels: const [
        TrialParcel(TrialPlace.bakery, 8, slots: 2),
        TrialParcel(TrialPlace.florist, 21, pickupAt: 8),
        TrialParcel(TrialPlace.market, 26),
      ],
      goals: const [3, 3, 3],
      points: {
        trialDepot: _point(0, 4),
        'bakery': _point(0, -8),
        'florist': _point(9, 4),
        'market': _point(14, 4),
      },
      buildings: {
        TrialPlace.bakery: _point(-3, -8),
        TrialPlace.florist: _point(9, 1),
        TrialPlace.market: _point(14, 7),
      },
      streets: [
        _street(trialDepot, 'bakery'),
        _street(trialDepot, 'florist'),
        _street('florist', 'market'),
      ],
      islands: const [
        TrialIsland(5, 0, 26, 22, [(-4, 0), (4, -5), (12, -5)]),
      ],
    ),
    DeliveryTrial(
      number: 9,
      seconds: 58,
      parcels: const [
        TrialParcel(TrialPlace.factory, 12),
        TrialParcel(TrialPlace.florist, 46, fragile: true),
        TrialParcel(TrialPlace.clinic, 54),
      ],
      goals: const [3, 3, 3],
      points: {
        trialDepot: _point(-10, 4),
        'yard': _point(-3, 4),
        'factory': _point(9, 4),
        'clinic': _point(-10, -4),
        'turn': _point(-3, -4),
        'florist': _point(9, -4),
      },
      buildings: {
        TrialPlace.factory: _point(11, 4),
        TrialPlace.florist: _point(9, -7),
        TrialPlace.clinic: _point(-13, -4),
      },
      streets: [
        _street(trialDepot, 'yard'),
        _street('yard', 'factory', rough: true),
        _street('yard', 'turn'),
        _street('turn', 'florist'),
        _street('florist', 'factory'),
        _street(trialDepot, 'clinic'),
        _street('clinic', 'turn'),
      ],
      islands: const [
        TrialIsland(0, 0, 30, 18, [(-7, 0), (2, 0), (6, 0)]),
      ],
    ),
  ];
}

enum TrialOutcome { early, onTime, late, damaged }

class TrialArrival {
  const TrialArrival(
    this.time, {
    required this.damaged,
    this.waited = 0,
    this.soaked = false,
  });

  final double time;
  final bool damaged;
  final bool soaked;
  final int waited;
  bool onTime(TrialParcel parcel) => !damaged && time <= parcel.deadline;

  TrialOutcome outcomeFor(TrialParcel parcel) {
    if (damaged) return TrialOutcome.damaged;
    if (!onTime(parcel)) return TrialOutcome.late;
    return parcel.deadline - time >= 5
        ? TrialOutcome.early
        : TrialOutcome.onTime;
  }
}

enum TrialRoute { shortcut, detour }

class TrialFork {
  const TrialFork(
    this.shortcut,
    this.detour, {
    this.vehicle = TrialVehicle.scooter,
  });

  final List<RoadEdge> shortcut;
  final List<RoadEdge> detour;
  final TrialVehicle vehicle;

  int secondsFor(TrialRoute route) =>
      pathFor(route)
          .fold<double>(0, (total, edge) => total + vehicle.secondsOn(edge))
          .ceil();

  List<RoadEdge> pathFor(TrialRoute route) =>
      route == TrialRoute.detour ? detour : shortcut;
}

class TrialPlan {
  const TrialPlan(this.roads, this.arrivals, {this.roadWaitSeconds = 0});

  final List<RoadEdge> roads;
  final Map<TrialParcel, TrialArrival> arrivals;
  final int roadWaitSeconds;
}

class TrialRun {
  TrialRun(this.level, {this.pauseAtDepot = false});

  final DeliveryTrial level;
  final bool pauseAtDepot;
  final _cargo = <TrialParcel>[];
  final _arrivals = <TrialParcel, TrialArrival>{};
  final _damaged = <TrialParcel>{};
  final _loadedAt = <TrialParcel, double>{};
  double? _waitingSince;
  TrialParcel? _queuedPickup;
  List<RoadEdge>? _drawing;
  List<RoadEdge> _drivenRoute = const [];
  int _nextRoad = 0;
  ({double at, int revision, TrialPlan plan})? _preview;
  int get capacity => level.vehicle.capacity;
  int get loadedSlots => _cargo.fold(0, (used, parcel) => used + parcel.slots);
  double _seconds(RoadEdge edge) => level.vehicle.secondsOn(edge);

  double now = 0;
  String node = trialDepot;
  RoadEdge? active;
  double _edgeStartedAt = 0;
  bool _returning = false;
  bool _moving = false;
  bool started = false;
  bool paused = false;
  TrialRoute? _route;
  TrialFork? fork;
  int roughEvent = 0;
  bool roughDamage = false;
  int routeRevision = 0;

  bool get finished =>
      now >= level.seconds || _arrivals.length == level.parcels.length;
  bool get atDepot => !_moving && !finished;
  List<TrialParcel> get cargo => List.unmodifiable(_cargo);
  TrialArrival? arrivalOf(TrialParcel parcel) => _arrivals[parcel];
  TrialParcel? get queuedPickup => _queuedPickup;
  bool get drawing => _drawing != null;
  bool get followingDrawing => _drivenRoute.isNotEmpty;
  bool get editingDrawing => drawing && atDepot && !paused;
  bool get planningClockStopped => atDepot && (drawing || pauseAtDepot);
  String get drawingEnd => _drawing?.lastOrNull?.to ?? trialDepot;

  List<TrialParcel> get unconnectedStops {
    var visited = 0;
    for (final edge in _drawing ?? const <RoadEdge>[]) {
      if (visited < _cargo.length && edge.to == _cargo[visited].id) visited++;
    }
    return _cargo.sublist(visited);
  }

  bool get drawingComplete =>
      _cargo.isNotEmpty &&
      unconnectedStops.isEmpty &&
      drawingEnd == _cargo.last.id;

  TrialParcel? get nextDrawingStop => !editingDrawing || drawingComplete
      ? null
      : unconnectedStops.firstOrNull ?? _cargo.lastOrNull;

  bool get canDispatch =>
      atDepot && !paused && _cargo.isNotEmpty && (!drawing || drawingComplete);

  Iterable<RoadEdge> get nextDrawingRoads =>
      editingDrawing && _cargo.isNotEmpty && !drawingComplete
      ? level.graph.edges.where((edge) => edge.from == drawingEnd)
      : const [];

  void setDrawing(bool enabled) {
    if (!level.supportsDrawing || !atDepot || paused || enabled == drawing) {
      return;
    }
    _drawing = enabled ? <RoadEdge>[] : null;
    routeRevision++;
  }

  bool drawTo(String stop) {
    final road = nextDrawingRoads.where((edge) => edge.to == stop).firstOrNull;
    if (road == null) return false;
    _drawing!.add(road);
    routeRevision++;
    return true;
  }

  /// Suggest a connection from the current draft without changing its roads.
  List<RoadEdge> get suggestedConnection {
    final goal = nextDrawingStop;
    if (goal == null) return const [];
    var time = now;
    var delivered = 0;
    for (final road in _drawing!) {
      time = _timeAfterRoad(road, time);
      final stop = _cargo.elementAtOrNull(delivered);
      if (stop != null && road.to == stop.id) {
        time = math.max(time, stop.opensAt.toDouble());
        delivered++;
      }
    }

    final safe = _cargo.skip(delivered).any((parcel) => parcel.fragile);
    final openings = <double>{
      time,
      if (level.gate case final gate?) gate.opensAt.toDouble(),
      for (final closure in level.closures) closure.opensAt.toDouble(),
    };
    var best = const <RoadEdge>[];
    var earliest = double.infinity;
    for (final opening in openings.where((opening) => opening >= time)) {
      final roads = level.path(drawingEnd, goal.id, opening, safe: safe);
      if (roads.isEmpty) continue;
      final arrival = roads.fold(time, (at, road) => _timeAfterRoad(road, at));
      if (arrival >= earliest) continue;
      best = roads;
      earliest = arrival;
    }
    return best;
  }

  double _timeAfterRoad(RoadEdge road, double from) {
    var departure = from;
    while (true) {
      final opens = level
          .blockedAt(departure)
          .where((closure) => closure.matches(road))
          .fold(
            departure,
            (at, closure) => math.max(at, closure.opensAt.toDouble()),
          );
      if (opens == departure) return departure + _seconds(road);
      departure = opens;
    }
  }

  bool connectDrawing() {
    final roads = suggestedConnection;
    if (roads.isEmpty) return false;
    _drawing!.addAll(roads);
    routeRevision++;
    return true;
  }

  void undoDrawing({bool all = false}) {
    if (!editingDrawing || _drawing!.isEmpty) return;
    if (all) {
      _drawing!.clear();
    } else {
      _drawing!.removeLast();
    }
    routeRevision++;
  }

  double? get roadOpensAt {
    if (!followingDrawing ||
        _nextRoad == _drivenRoute.length ||
        active != null) {
      return null;
    }
    final road = _drivenRoute[_nextRoad];
    final closures = level
        .blockedAt(now)
        .where((closure) => closure.matches(road));
    return closures.isEmpty
        ? null
        : closures
              .map((closure) => closure.opensAt.toDouble())
              .reduce(math.max);
  }

  TrialParcel? get waitingFor {
    final parcel = _cargo.firstOrNull;
    return active == null &&
            parcel != null &&
            node == parcel.id &&
            target == parcel.id &&
            now < parcel.opensAt
        ? parcel
        : null;
  }

  /// Replay the loaded trip as if it left now, choosing a paved detour at forks.
  TrialPlan get plannedTrip {
    if (!atDepot || _cargo.isEmpty || (drawing && !drawingComplete)) {
      return const TrialPlan([], {});
    }
    if (_preview case final saved?
        when saved.at == now && saved.revision == routeRevision) {
      return saved.plan;
    }

    final dryRun = TrialRun(level)..now = now;
    if (_drawing case final roads?) dryRun._drawing = [...roads];
    dryRun._cargo.addAll(_cargo);
    dryRun._loadedAt.addAll(_loadedAt);
    dryRun._damaged.addAll(_damaged);
    dryRun.dispatch();
    final roads = <RoadEdge>[];
    var roadWait = 0.0;
    while (!dryRun.finished && dryRun._cargo.isNotEmpty) {
      if (dryRun.fork != null) dryRun.selectRoute(TrialRoute.detour);
      final edge = dryRun.active;
      final double next;
      if (edge != null) {
        roads.add(edge);
        next = dryRun._edgeStartedAt + _seconds(edge);
      } else if (dryRun.waitingFor case final parcel?) {
        next = parcel.opensAt.toDouble();
      } else if (dryRun.roadOpensAt case final opens?) {
        next = math.min(opens, level.seconds.toDouble());
        roadWait += next - dryRun.now;
      } else {
        next = level
            .blockedAt(dryRun.now)
            .fold<double>(
              level.seconds.toDouble(),
              (first, road) => math.min(first, road.opensAt.toDouble()),
            );
      }
      dryRun.advance(math.max(.000001, next - dryRun.now));
    }

    final plan = TrialPlan(
      List.unmodifiable(roads),
      Map.unmodifiable(dryRun._arrivals),
      roadWaitSeconds: roadWait.ceil(),
    );
    _preview = (at: now, revision: routeRevision, plan: plan);
    return plan;
  }

  int get onTime =>
      _arrivals.entries.where((entry) => entry.value.onTime(entry.key)).length;
  int get stars => level.starsFor(onTime);
  String get target =>
      _returning || _cargo.isEmpty ? trialDepot : _cargo.first.id;
  double get edgeProgress => active == null
      ? 0
      : ((now - _edgeStartedAt) / _seconds(active!)).clamp(0, 1);

  bool get _carryingFragile =>
      _cargo.any((parcel) => parcel.fragile && !_damaged.contains(parcel));

  List<RoadEdge> get trail {
    if (fork case final junction?) return junction.shortcut;
    if (finished) return const [];
    if (atDepot) {
      return _drawing == null
          ? plannedTrip.roads
          : List.unmodifiable(_drawing!);
    }
    if (followingDrawing) return [?active, ..._drivenRoute.skip(_nextRoad)];
    final from = active?.to ?? node;
    return [
      ?active,
      ...level.path(from, target, now, safe: _route == TrialRoute.detour),
    ];
  }

  bool isDamaged(TrialParcel parcel) => _damaged.contains(parcel);

  /// Seconds before [parcel] gets soaked in the rain, or null when it cannot.
  double? dryFor(TrialParcel parcel) {
    final limit = level.hazard?.soakAfter;
    final loaded = _loadedAt[parcel];
    if (limit == null || loaded == null || level.hazard!.protected) return null;
    return math.max(0, limit - (now - loaded));
  }

  bool _soaked(TrialParcel parcel) => dryFor(parcel) == 0;

  bool canChoose(TrialParcel parcel) {
    if (paused ||
        finished ||
        followingDrawing ||
        !level.parcels.contains(parcel) ||
        _arrivals.containsKey(parcel)) {
      return false;
    }
    if (!_cargo.contains(parcel) &&
        parcel.pickupAt > 0 &&
        started &&
        (!atDepot || now < parcel.pickupAt)) {
      return true;
    }
    if (atDepot) {
      return now >= parcel.pickupAt &&
          (_cargo.contains(parcel) || loadedSlots + parcel.slots <= capacity);
    }
    return _cargo.contains(parcel);
  }

  void choose(TrialParcel parcel) {
    if (!canChoose(parcel)) return;
    if (parcel.pickupAt > 0 &&
        !_cargo.contains(parcel) &&
        (!atDepot || now < parcel.pickupAt)) {
      _queuedPickup = _queuedPickup == parcel ? null : parcel;
    } else if (atDepot) {
      if (!_cargo.remove(parcel)) _cargo.add(parcel);
      _loadQueuedPickup();
      routeRevision++;
    } else {
      final previous = target;
      _cargo
        ..remove(parcel)
        ..insert(0, parcel);
      _returning = false;
      if (target != previous) _resetRoute();
    }
  }

  void moveEarlier(TrialParcel parcel) {
    final index = _cargo.indexOf(parcel);
    if (!atDepot || paused || index <= 0) return;
    _cargo
      ..removeAt(index)
      ..insert(index - 1, parcel);
    routeRevision++;
  }

  void dispatch() {
    if (!canDispatch) return;
    if (_drawing case final roads?) {
      _drivenRoute = List.of(roads);
      _nextRoad = 0;
      roads.clear();
      routeRevision++;
    }
    for (final parcel in _cargo) {
      _loadedAt.putIfAbsent(parcel, () => now);
    }
    started = true;
    _moving = true;
    _returning = false;
    _depart();
  }

  void returnToDepot() {
    if (!_moving || paused || finished) return;
    _returning = true;
    _drivenRoute = const [];
    _resetRoute();
  }

  void selectRoute(TrialRoute route) {
    final junction = fork;
    if (junction == null || paused || finished) return;
    fork = null;
    _route = route;
    routeRevision++;
    _enter(junction.pathFor(route).first);
  }

  void _resetRoute() {
    routeRevision++;
    _route = null;
    fork = null;
    _waitingSince = null;
    if (active == null) _depart();
  }

  void advance(double seconds) {
    if (!started ||
        paused ||
        finished ||
        planningClockStopped ||
        seconds <= 0) {
      return;
    }
    final until = math.min(now + seconds, level.seconds.toDouble());
    while (now < until && !finished) {
      final edge = active;
      if (edge == null) {
        final waiting = waitingFor;
        if (waiting != null) {
          now = math.min(until, waiting.opensAt.toDouble());
          if (now >= waiting.opensAt) {
            _arrive();
            _depart();
          }
          continue;
        }
        if (roadOpensAt case final opens?) {
          now = math.min(until, opens);
          if (!finished && now >= opens) _depart();
          continue;
        }
        now = until;
        if (finished) {
          fork = null;
        } else {
          _depart();
        }
        break;
      }
      final reaches = _edgeStartedAt + _seconds(edge);
      now = math.min(until, reaches);
      if (now == reaches) {
        node = edge.to;
        active = null;
        _arrive();
        _depart();
        if (planningClockStopped) break;
      }
    }
    _loadQueuedPickup();
  }

  void _loadQueuedPickup() {
    final parcel = _queuedPickup;
    if (parcel == null ||
        !atDepot ||
        loadedSlots + parcel.slots > capacity ||
        now < parcel.pickupAt) {
      return;
    }
    _cargo.add(parcel);
    _queuedPickup = null;
    routeRevision++;
  }

  void _arrive() {
    final parcel = followingDrawing
        ? (_cargo.firstOrNull?.id == node ? _cargo.first : null)
        : _cargo.where((parcel) => parcel.id == node).firstOrNull;
    if (parcel != null) {
      final deliveredTarget = target == parcel.id;
      if (now < parcel.opensAt) {
        if (deliveredTarget) _waitingSince = now;
      } else {
        final soaked = _soaked(parcel);
        _arrivals[parcel] = TrialArrival(
          now,
          damaged: _damaged.remove(parcel) | soaked,
          soaked: soaked,
          waited: deliveredTarget && _waitingSince != null
              ? (now - _waitingSince! - 1e-9).ceil()
              : 0,
        );
        _cargo.remove(parcel);
        if (deliveredTarget) {
          _route = null;
          _waitingSince = null;
        }
      }
    }
    if (node == trialDepot && _returning) {
      _moving = false;
      _returning = false;
    }
  }

  void _depart() {
    if (!_moving || finished) return;
    if (node == target) {
      if (waitingFor != null) return;
      _moving = false;
      _returning = false;
      _route = null;
      return;
    }
    if (followingDrawing && _nextRoad < _drivenRoute.length) {
      final road = _drivenRoute[_nextRoad];
      if (level.isBlocked(road, now)) return;
      _nextRoad++;
      _enter(road);
      return;
    }
    _drivenRoute = const [];
    final route = level.path(
      node,
      target,
      now,
      safe: _route == TrialRoute.detour,
    );
    if (route.isEmpty) {
      fork = null;
      return;
    }
    if (_route == null &&
        _carryingFragile &&
        route.any((edge) => edge.isRough)) {
      final detour = level.path(node, target, now, safe: true);
      if (detour.isNotEmpty && detour.first != route.first) {
        fork = TrialFork(route, detour, vehicle: level.vehicle);
        return;
      }
    }
    fork = null;
    _enter(route.first);
  }

  void _enter(RoadEdge edge) {
    if (edge.isRough) {
      roughEvent++;
      final damageBefore = _damaged.length;
      _damaged.addAll(_cargo.where((parcel) => parcel.fragile));
      roughDamage = _damaged.length > damageBefore;
    }
    active = edge;
    _edgeStartedAt = now;
  }
}
