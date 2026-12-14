import 'dart:math' as math;

import 'road_graph.dart';

enum TrialPlace { bakery, market, florist, clinic, factory, pier }

typedef TrialPoint = ({int x, int y});
typedef TrialStreet = ({String from, String to, int seconds, bool rough});

const trialDepot = 'depot';
const _speed = 36.0;
const _trialTravelScale = .60;

TrialPoint _point(int x, int y) => (x: x, y: y);

TrialStreet _street(
  String from,
  String to,
  int seconds, {
  bool rough = false,
}) => (from: from, to: to, seconds: seconds, rough: rough);

int trialSeconds(RoadEdge edge) => (edge.minutesAt(_speed) * 60).round();

class TrialParcel {
  const TrialParcel(this.place, this.deadline, {this.fragile = false});

  final TrialPlace place;
  final int deadline;
  final bool fragile;
  String get id => place.name;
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
    required List<TrialStreet> streets,
    required this.buildings,
    required this.islands,
    this.gate,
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
            distanceMeters: (street.seconds * _trialTravelScale).round() * 10.0,
            baseSpeedKph: _speed,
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
    final closure = gate;
    _closedGraph = closure == null
        ? graph
        : graph.withEdges(edges.where((edge) => !closure.matches(edge)));
  }

  final int number;
  final int seconds;
  final List<TrialParcel> parcels;
  final List<int> goals;
  final Map<String, TrialPoint> points;
  final Map<TrialPlace, TrialPoint> buildings;
  final List<TrialIsland> islands;
  final TrialGate? gate;
  late final RoadGraph graph;
  late final RoadGraph _closedGraph;

  bool get gateIsBridge {
    final closure = gate;
    return closure != null &&
        districtOf(closure.from) != districtOf(closure.to);
  }

  int starsFor(int onTime) => goals.where((goal) => onTime >= goal).length;

  List<RoadEdge> path(
    String from,
    String to,
    double now, {
    required bool safe,
  }) {
    final roads = gate?.blocks(now) == true ? _closedGraph : graph;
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
        _street(trialDepot, 'corner', 5),
        _street('corner', 'bakery', 5),
        _street('corner', 'east', 5),
      ],
      islands: const [
        TrialIsland(0, 0, 24, 14, [(-5, -3), (8, -2), (5, 6)]),
      ],
    ),
    DeliveryTrial(
      number: 2,
      seconds: 55,
      parcels: const [
        TrialParcel(TrialPlace.bakery, 14),
        TrialParcel(TrialPlace.market, 19),
        TrialParcel(TrialPlace.florist, 46),
      ],
      goals: const [1, 2, 3],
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
        TrialPlace.florist: _point(11, -4),
      },
      streets: [
        _street(trialDepot, 'corner', 8),
        _street('corner', 'market', 8),
        _street('corner', 'bakery', 6),
        _street('market', 'florist', 6),
        _street('bakery', 'florist', 5),
      ],
      islands: const [
        TrialIsland(0, 0, 26, 16, [(1, 0), (5, 0), (-5, 0)]),
      ],
    ),
    DeliveryTrial(
      number: 3,
      seconds: 55,
      parcels: const [
        TrialParcel(TrialPlace.market, 22),
        TrialParcel(TrialPlace.bakery, 32),
        TrialParcel(TrialPlace.clinic, 42),
      ],
      goals: const [1, 2, 3],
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
        _street(trialDepot, 'market', 10),
        _street(trialDepot, 'clinic', 8),
        _street('market', 'bakery', 6),
        _street(trialDepot, 'westBank', 5),
        _street('westBank', 'eastBank', 12),
        _street('eastBank', 'market', 5),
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
        TrialParcel(TrialPlace.factory, 12),
        TrialParcel(TrialPlace.clinic, 19),
      ],
      goals: const [1, 2, 3],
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
        _street(trialDepot, 'yard', 6),
        _street('yard', 'factory', 5, rough: true),
        _street('yard', 'turn', 6),
        _street('turn', 'florist', 9),
        _street('florist', 'factory', 6),
        _street(trialDepot, 'clinic', 7),
        _street('clinic', 'turn', 8),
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
        TrialParcel(TrialPlace.clinic, 54),
      ],
      goals: const [2, 3, 4],
      points: {
        trialDepot: _point(-8, 0),
        'pier': _point(8, 0),
        'florist': _point(8, -6),
        'market': _point(-8, -6),
        'clinic': _point(-8, 6),
        'eastBank': _point(8, 6),
        'eastLane': _point(12, 6),
        'eastNorth': _point(12, -6),
      },
      buildings: {
        TrialPlace.pier: _point(5, 0),
        TrialPlace.florist: _point(5, -6),
        TrialPlace.market: _point(-11, -6),
        TrialPlace.clinic: _point(-11, 6),
      },
      streets: [
        _street(trialDepot, 'pier', 10),
        _street('pier', 'florist', 8),
        _street(trialDepot, 'market', 8),
        _street(trialDepot, 'clinic', 8),
        _street('clinic', 'eastBank', 10),
        _street('eastBank', 'pier', 5, rough: true),
        _street('eastBank', 'eastLane', 6),
        _street('eastLane', 'eastNorth', 16),
        _street('eastNorth', 'florist', 5),
      ],
      islands: const [
        TrialIsland(-9, 0, 10, 18, [(-11, -1), (-11, 3)]),
        TrialIsland(9, 0, 12, 18, [(10, -2), (10, 3), (5, 5)]),
      ],
      gate: const TrialGate(trialDepot, 'pier', 11, 35),
    ),
    DeliveryTrial(
      number: 6,
      seconds: 68,
      parcels: const [
        TrialParcel(TrialPlace.factory, 8),
        TrialParcel(TrialPlace.clinic, 15),
        TrialParcel(TrialPlace.bakery, 33),
        TrialParcel(TrialPlace.market, 39),
        TrialParcel(TrialPlace.florist, 62, fragile: true),
      ],
      goals: const [3, 4, 5],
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
        _street(trialDepot, 'yard', 5),
        _street('yard', 'factory', 4, rough: true),
        _street('yard', 'turn', 5),
        _street('turn', 'florist', 7),
        _street('florist', 'factory', 5),
        _street(trialDepot, 'clinic', 5),
        _street('clinic', 'turn', 7),
        _street('turn', 'bakery', 5),
        _street('florist', 'market', 5),
        _street('bakery', 'market', 6),
      ],
      islands: const [
        TrialIsland(0, -2, 28, 20, [(-6, 0), (2, -6), (5, 0)]),
      ],
      gate: const TrialGate('turn', 'florist', 22, 46),
    ),
  ];
}

enum TrialOutcome { early, onTime, late, damaged }

class TrialArrival {
  const TrialArrival(this.time, {required this.damaged});

  final double time;
  final bool damaged;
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
  const TrialFork(this.shortcut, this.detour);

  final List<RoadEdge> shortcut;
  final List<RoadEdge> detour;

  int secondsFor(TrialRoute route) =>
      pathFor(route).fold(0, (total, edge) => total + trialSeconds(edge));

  List<RoadEdge> pathFor(TrialRoute route) =>
      route == TrialRoute.detour ? detour : shortcut;
}

class TrialRun {
  TrialRun(this.level);

  final DeliveryTrial level;
  final _cargo = <TrialParcel>[];
  final _arrivals = <TrialParcel, TrialArrival>{};
  final _damaged = <TrialParcel>{};
  static const capacity = 2;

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

  /// Empty returns run at twice the playback speed. Deadlines still count down
  /// in simulation seconds so returning faster cannot change the star result.
  bool get returningEmpty => _moving && _cargo.isEmpty && !finished;
  bool get finished =>
      now >= level.seconds || _arrivals.length == level.parcels.length;
  bool get atDepot => !_moving && !finished;
  List<TrialParcel> get cargo => List.unmodifiable(_cargo);
  TrialArrival? arrivalOf(TrialParcel parcel) => _arrivals[parcel];
  int get onTime =>
      _arrivals.entries.where((entry) => entry.value.onTime(entry.key)).length;
  int get stars => level.starsFor(onTime);
  String get target =>
      _returning || _cargo.isEmpty ? trialDepot : _cargo.first.id;
  double get edgeProgress => active == null
      ? 0
      : ((now - _edgeStartedAt) / trialSeconds(active!)).clamp(0, 1);

  bool get _carryingFragile =>
      _cargo.any((parcel) => parcel.fragile && !_damaged.contains(parcel));

  List<RoadEdge> get trail {
    if (fork case final junction?) return junction.shortcut;
    if (!_moving && _cargo.isEmpty) return const [];
    final from = active?.to ?? node;
    return [
      ?active,
      ...level.path(from, target, now, safe: _route == TrialRoute.detour),
    ];
  }

  bool isDamaged(TrialParcel parcel) => _damaged.contains(parcel);

  bool canChoose(TrialParcel parcel) =>
      !paused &&
      !finished &&
      !_arrivals.containsKey(parcel) &&
      (atDepot
          ? _cargo.contains(parcel) || _cargo.length < capacity
          : _cargo.contains(parcel));

  void choose(TrialParcel parcel) {
    if (!canChoose(parcel)) return;
    if (atDepot) {
      if (!_cargo.remove(parcel)) _cargo.add(parcel);
    } else {
      final previous = target;
      _cargo
        ..remove(parcel)
        ..insert(0, parcel);
      _returning = false;
      if (target != previous) _resetRoute();
    }
  }

  void dispatch() {
    if (!atDepot || _cargo.isEmpty || paused) return;
    started = true;
    _moving = true;
    _returning = false;
    _depart();
  }

  void returnToDepot() {
    if (!_moving || paused || finished) return;
    _returning = true;
    _resetRoute();
  }

  void selectRoute(TrialRoute route) {
    final junction = fork;
    if (junction == null || paused || finished) return;
    fork = null;
    _route = route;
    _enter(junction.pathFor(route).first);
  }

  void _resetRoute() {
    _route = null;
    fork = null;
    if (active == null) _depart();
  }

  void advance(double seconds) {
    if (!started || paused || finished || seconds <= 0) return;
    final until = math.min(now + seconds, level.seconds.toDouble());
    while (now < until && !finished) {
      final edge = active;
      if (edge == null) {
        now = until;
        if (finished) {
          fork = null;
        } else {
          _depart();
        }
        return;
      }
      final reaches = _edgeStartedAt + trialSeconds(edge);
      now = math.min(until, reaches);
      if (now == reaches) {
        node = edge.to;
        active = null;
        _arrive();
        _depart();
      }
    }
  }

  void _arrive() {
    final parcel = _cargo.where((parcel) => parcel.id == node).firstOrNull;
    if (parcel != null) {
      final deliveredTarget = target == parcel.id;
      _arrivals[parcel] = TrialArrival(now, damaged: _damaged.remove(parcel));
      _cargo.remove(parcel);
      if (deliveredTarget) _route = null;
    }
    if (node == trialDepot && _returning) {
      _moving = false;
      _returning = false;
    }
  }

  void _depart() {
    if (!_moving || finished) return;
    if (node == target) {
      _moving = false;
      _returning = false;
      _route = null;
      return;
    }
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
        fork = TrialFork(route, detour);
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
