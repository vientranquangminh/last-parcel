import 'dart:math' as math;

import 'road_graph.dart';

part 'trial_stroke.dart';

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

class TrialPass {
  const TrialPass(this.from, this.to, this.coins);

  final String from;
  final String to;
  final int coins;

  bool matches(RoadEdge road) =>
      (road.from == from && road.to == to) ||
      (road.from == to && road.to == from);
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
    this.passes = const [],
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
    final spanX = points.values.fold(
      20,
      (span, point) => math.max(span, point.x.abs()),
    );
    final spanY = points.values.fold(
      15,
      (span, point) => math.max(span, point.y.abs()),
    );
    graph = RoadGraph([
      for (final MapEntry(key: id, value: point) in points.entries)
        RoadNode(
          id,
          (point.x + spanX) / (2 * spanX),
          (point.y + spanY) / (2 * spanY),
          'residential',
          id == trialDepot
              ? RoadNodeKind.depot
              : parcels.any((parcel) => parcel.id == id)
              ? RoadNodeKind.delivery
              : RoadNodeKind.junction,
        ),
    ], edges);
    _autoEdges = passes.isEmpty
        ? edges
        : edges
              .where((edge) => !passes.any((pass) => pass.matches(edge)))
              .toList();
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
    passes: passes,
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
  final List<TrialPass> passes;
  final TrialHazard? hazard;
  final TrialVehicle vehicle;
  bool get supportsDrawing => number > 0;
  late final RoadGraph graph;
  late final List<RoadEdge> _autoEdges;
  late final RoadGraph _autoGraph = passes.isEmpty
      ? graph
      : graph.withEdges(_autoEdges);

  Iterable<TrialGate> get scheduledClosures sync* {
    if (gate case final primary?) yield primary;
    yield* closures;
  }

  int passCost(Iterable<RoadEdge> route) => passes
      .where((pass) => route.any(pass.matches))
      .fold(0, (sum, pass) => sum + pass.coins);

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
        ? _autoGraph
        : _blockedGraphs.putIfAbsent(
            blocked.map((closure) => '${closure.from}-${closure.to}').join(),
            () => graph.withEdges(
              _autoEdges.where(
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

  /// Keep the footprint of a landmark away from every nearby road.
  late final Map<TrialPlace, TrialPoint> curbsideBuildings = () {
    final sites = <TrialPlace, TrialPoint>{};
    for (final MapEntry(key: place, value: preferred) in buildings.entries) {
      final candidates = <TrialPoint>[];
      final island = districtOf(place.name);
      for (var dx = -8; dx <= 8; dx++) {
        for (var dy = -8; dy <= 8; dy++) {
          final point = (x: preferred.x + dx, y: preferred.y + dy);
          if (island >= 0) {
            final bank = islands[island];
            if ((point.x - bank.x).abs() * 2 > bank.width ||
                (point.y - bank.y).abs() * 2 > bank.height) {
              continue;
            }
          }
          if (roadClearance(point) >= 2.75 &&
              sites.values.every((other) => _distance(point, other) >= 3)) {
            candidates.add(point);
          }
        }
      }
      candidates.sort(
        (a, b) => _distance(a, preferred).compareTo(_distance(b, preferred)),
      );
      sites[place] = candidates.firstOrNull ?? preferred;
    }
    return Map<TrialPlace, TrialPoint>.unmodifiable(sites);
  }();

  double roadClearance(TrialPoint site) {
    var gap = double.infinity;
    for (final street in streets) {
      final a = points[street.from]!;
      final b = points[street.to]!;
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final fraction =
          (((site.x - a.x) * dx + (site.y - a.y) * dy) / (dx * dx + dy * dy))
              .clamp(0.0, 1.0);
      gap = math.min(gap, _distance(site, _lerpPoint(a, b, fraction)));
    }
    return gap;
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
  TrialRun(this.level, {bool drawRoute = false})
    : _stroke = drawRoute && level.supportsDrawing ? _TrialStroke(level) : null,
      _drawing = drawRoute && level.supportsDrawing;

  final DeliveryTrial level;
  final _cargo = <TrialParcel>[];
  final _arrivals = <TrialParcel, TrialArrival>{};
  final _damaged = <TrialParcel>{};
  final _loadedAt = <TrialParcel, double>{};
  double? _waitingSince;
  TrialParcel? _queuedPickup;
  final _TrialStroke? _stroke;
  bool _drawing;
  TrialRoutePoint? strokeParked;
  List<TrialStrokeEdge> _drivenRoute = const [];
  int _nextRoad = 0;
  int? _pickupReadyAt;
  Map<int, List<TrialParcel>> _reloads = const {};
  ({
    int revision,
    Map<int, List<TrialParcel>> loads,
    List<TrialParcel> orders,
    List<TrialStrokeEdge> sections,
    int slots,
  })?
  _draft;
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
      now >= level.seconds ||
      (_arrivals.length == level.parcels.length &&
          (!followingDrawing ||
              (_nextRoad == _drivenRoute.length &&
                  active == null &&
                  waitingFor == null)));
  bool get atDepot => !_moving && !finished;
  List<TrialParcel> get cargo => List.unmodifiable(_cargo);
  TrialArrival? arrivalOf(TrialParcel parcel) => _arrivals[parcel];
  TrialParcel? get queuedPickup => _queuedPickup;
  bool get drawing => _drawing;
  bool get canSwitchRouting => _stroke != null && !started && !paused;
  void toggleRouting() {
    if (!canSwitchRouting) return;
    _drawing = !_drawing;
    _cargo.clear();
    routeRevision++;
  }

  bool get followingDrawing => _drivenRoute.isNotEmpty;
  bool get editingDrawing => drawing && atDepot && !paused;
  bool get planningClockStopped =>
      atDepot &&
      _stroke != null &&
      (drawing ||
          !started ||
          level.parcels.every(
            (parcel) => parcel.pickupAt <= now || arrivalOf(parcel) != null,
          ));
  TrialRoutePoint get drawingEnd => _stroke?.end ?? level.points[trialDepot]!;

  // Each depot visit starts a new load. A stop passed with no space in that
  // load stays pending and can be visited again after reloading.
  ({
    int revision,
    Map<int, List<TrialParcel>> loads,
    List<TrialParcel> orders,
    List<TrialStrokeEdge> sections,
    int slots,
  })
  get _draftPlan {
    if (_draft case final cached? when cached.revision == routeRevision) {
      return cached;
    }
    var load = <TrialParcel>[];
    final loads = {0: load};
    final assigned = <TrialParcel>{};
    final orders = {for (final parcel in level.parcels) parcel.id: parcel};
    var slots = 0;
    final sections = _stroke!.sections;
    for (final (index, road) in sections.indexed) {
      if (road.checkpoint == trialDepot) {
        load = [];
        loads[index + 1] = load;
        slots = 0;
      } else if (orders[road.checkpoint] case final parcel?
          when slots + parcel.slots <= capacity && assigned.add(parcel)) {
        load.add(parcel);
        slots += parcel.slots;
      }
    }
    return _draft = (
      revision: routeRevision,
      loads: loads,
      orders: List.unmodifiable(assigned),
      sections: sections,
      slots: slots,
    );
  }

  List<TrialParcel> get drawingOrders => _draftPlan.orders;

  int get drawingLoadedSlots => _draftPlan.slots;

  /// Ignore empty depot visits when numbering actual delivery loads.
  int get drawingTripNumber {
    final loads = _draftPlan.loads.values;
    return 1 +
        loads.take(loads.length - 1).where((load) => load.isNotEmpty).length;
  }

  Iterable<List<TrialParcel>> get drawingLoads => _draftPlan.loads.values
      .where((load) => load.isNotEmpty)
      .map(List<TrialParcel>.unmodifiable);

  bool drawingCanFit(TrialParcel parcel) =>
      drawingLoadedSlots + parcel.slots <= capacity;

  bool get drawingNeedsReload =>
      !drawingComplete &&
      _distance(drawingEnd, level.points[trialDepot]!) > .85 &&
      level.parcels
          .where((parcel) => !drawingOrders.contains(parcel))
          .every((parcel) => !drawingCanFit(parcel));

  bool get drawingComplete => drawingOrders.length == level.parcels.length;

  int get drawnPassCost => drawing ? level.passCost(_draftPlan.sections) : 0;

  bool get headingForReload =>
      followingDrawing &&
      !finished &&
      _cargo.isEmpty &&
      level.parcels.any((parcel) => !_arrivals.containsKey(parcel));

  TrialRoutePoint get vehiclePosition {
    final edge = active;
    if (edge is TrialStrokeEdge) return edge.pointAt(edgeProgress);
    return strokeParked ?? level.points[node]!;
  }

  int? get waitingForPickup => _pickupReadyAt;

  bool get canDispatch =>
      atDepot && !paused && (drawing ? drawingComplete : _cargo.isNotEmpty);

  void beginDrawingStroke() {
    if (editingDrawing) _stroke!.begin();
  }

  bool drawToPoint(TrialRoutePoint point, {bool softenCorner = false}) {
    if (!editingDrawing) return false;
    final move = _stroke!.add(point, softenCorner: softenCorner);
    if (move.changed) routeRevision++;
    return move.accepted;
  }

  void undoDrawing({bool all = false}) {
    if (!editingDrawing || _stroke!.isEmpty) return;
    _stroke.undo(all: all);
    routeRevision++;
  }

  double? get roadOpensAt {
    if (!_moving ||
        finished ||
        active != null ||
        fork != null ||
        waitingFor != null) {
      return null;
    }
    final blocked = level.blockedAt(now);
    if (blocked.isEmpty) return null;
    if (followingDrawing) {
      if (_nextRoad == _drivenRoute.length) return null;
      final road = _drivenRoute[_nextRoad];
      if (!road.entersRoad) return null;
      final reopenings = blocked
          .where((closure) => closure.matches(road))
          .map((closure) => closure.opensAt.toDouble());
      return reopenings.isEmpty ? null : reopenings.reduce(math.max);
    }
    final safe = _route == TrialRoute.detour;
    if (level.path(node, target, now, safe: safe).isNotEmpty) return null;
    final openings = [
      if (level.gate case final gate?) gate.opensAt.toDouble(),
      for (final closure in level.closures) closure.opensAt.toDouble(),
    ]..sort();
    return openings
        .where(
          (time) =>
              time > now &&
              level.path(node, target, time, safe: safe).isNotEmpty,
        )
        .firstOrNull;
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
    if (!atDepot || (drawing ? !drawingComplete : _cargo.isEmpty)) {
      return const TrialPlan([], {});
    }
    if (_preview case final saved?
        when saved.at == now && saved.revision == routeRevision) {
      return saved.plan;
    }

    final dryRun = TrialRun(level, drawRoute: drawing)..now = now;
    if (drawing) {
      dryRun
        ..routeRevision = routeRevision
        .._draft = _draftPlan;
    }
    dryRun._cargo.addAll(_cargo);
    dryRun._loadedAt.addAll(_loadedAt);
    dryRun._damaged.addAll(_damaged);
    dryRun.dispatch();
    final roads = <RoadEdge>[];
    var roadWait = 0.0;
    while (!dryRun.finished && (drawing || dryRun._cargo.isNotEmpty)) {
      if (dryRun.fork != null) dryRun.selectRoute(TrialRoute.detour);
      final edge = dryRun.active;
      final double next;
      if (edge != null) {
        roads.add(edge);
        next = dryRun._edgeStartedAt + _seconds(edge);
      } else if (dryRun.waitingForPickup case final pickup?) {
        next = pickup.toDouble();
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
      return drawing ? _draftPlan.sections : plannedTrip.roads;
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
  double? loadedAt(TrialParcel parcel) => _loadedAt[parcel];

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
        drawing ||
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
    if (drawing) {
      _reloads = _draftPlan.loads;
      _drivenRoute = _draftPlan.sections;
      _nextRoad = 0;
      strokeParked = level.points[trialDepot];
      routeRevision++;
      _loadDrawnLeg();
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
    if (!_moving || paused || finished || followingDrawing) return;
    _returning = true;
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
        if (_pickupReadyAt case final pickup?) {
          now = math.min(until, pickup.toDouble());
          if (now >= pickup) {
            _pickupReadyAt = null;
            _loadDrawnLeg();
            _depart();
          }
          continue;
        }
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
        active = null;
        if (edge is TrialStrokeEdge) {
          strokeParked = edge.points.last;
          if (edge.checkpoint case final checkpoint?) {
            node = checkpoint;
            _arrive();
          }
        } else {
          node = edge.to;
          _arrive();
        }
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
    if (node == trialDepot && followingDrawing) _loadDrawnLeg();
    if (node == trialDepot && _returning) {
      _moving = false;
      _returning = false;
    }
  }

  void _loadDrawnLeg() {
    final load = _reloads[_nextRoad]!;
    final release = load.fold(
      0,
      (latest, parcel) => math.max(latest, parcel.pickupAt),
    );
    if (now < release) {
      _pickupReadyAt = release;
      return;
    }
    _cargo.addAll(load);
    for (final parcel in load) {
      _loadedAt[parcel] = now;
    }
  }

  void _depart() {
    if (!_moving || finished || waitingFor != null || _pickupReadyAt != null) {
      return;
    }
    if (followingDrawing && _nextRoad < _drivenRoute.length) {
      final road = _drivenRoute[_nextRoad];
      if (road.entersRoad && level.isBlocked(road, now)) return;
      _nextRoad++;
      _enter(road);
      return;
    }
    if (node == target) {
      _moving = false;
      _returning = false;
      _route = null;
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
    if (edge.isRough && (edge is! TrialStrokeEdge || edge.entersRoad)) {
      roughEvent++;
      final damageBefore = _damaged.length;
      _damaged.addAll(_cargo.where((parcel) => parcel.fragile));
      roughDamage = _damaged.length > damageBefore;
    }
    active = edge;
    _edgeStartedAt = now;
  }
}
