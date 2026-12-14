import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';

enum RoadNodeKind { junction, depot, delivery }

class RoadNode extends Equatable {
  const RoadNode(this.id, this.x, this.y, this.districtId, this.kind);

  final String id;
  final double x;
  final double y;
  final String districtId;
  final RoadNodeKind kind;

  @override
  List<Object> get props => [id, x, y, districtId, kind];
}

class RoadEdge extends Equatable {
  RoadEdge({
    required this.id,
    required this.from,
    required this.to,
    required this.distanceMeters,
    required this.baseSpeedKph,
    this.trafficMultiplier = 1,
    this.isClosed = false,
    this.isRough = false,
    Set<String> allowedVehicleTags = const {},
  }) : allowedVehicleTags = Set.unmodifiable(allowedVehicleTags);

  final String id;
  final String from;
  final String to;
  final double distanceMeters;
  final double baseSpeedKph;
  final double trafficMultiplier;
  final bool isClosed;
  final bool isRough;
  final Set<String> allowedVehicleTags;

  double minutesAt(double vehicleSpeedKph) =>
      distanceMeters /
      1000 /
      math.min(baseSpeedKph, vehicleSpeedKph) *
      60 *
      trafficMultiplier;

  @override
  List<Object> get props => [
    id,
    from,
    to,
    distanceMeters,
    baseSpeedKph,
    trafficMultiplier,
    isClosed,
    isRough,
    allowedVehicleTags,
  ];
}

/// Where a map's addresses and islands sit in the 3D city, in world units.
class MapLayout {
  const MapLayout(this.json);

  final Map<String, dynamic> json;

  /// Reads a layout from a graph file, or null when the map has none.
  static MapLayout? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    if (json['positions'] is! Map || json['islands'] is! List) {
      throw const FormatException('Invalid map layout.');
    }
    return MapLayout(json);
  }
}

class RoadGraph {
  RoadGraph(Iterable<RoadNode> nodes, Iterable<RoadEdge> edges, {this.layout})
    : nodes = Map.unmodifiable({for (final node in nodes) node.id: node}),
      edges = List.unmodifiable(edges) {
    if (this.nodes.length != nodes.length) {
      throw const FormatException('Duplicate road node ID.');
    }
    final depots = this.nodes.values.where(
      (node) => node.kind == RoadNodeKind.depot,
    );
    if (depots.length != 1) {
      throw const FormatException('Expected exactly one depot.');
    }
    if (this.nodes.values.any(
      (node) =>
          node.id.isEmpty ||
          node.districtId.isEmpty ||
          !node.x.isFinite ||
          node.x < 0 ||
          node.x > 1 ||
          !node.y.isFinite ||
          node.y < 0 ||
          node.y > 1,
    )) {
      throw const FormatException('Invalid road node.');
    }
    depot = depots.single;
    final edgeIds = <String>{};
    for (final edge in this.edges) {
      if (edge.id.isEmpty ||
          !edgeIds.add(edge.id) ||
          !this.nodes.containsKey(edge.from) ||
          !this.nodes.containsKey(edge.to) ||
          edge.from == edge.to ||
          !edge.distanceMeters.isFinite ||
          edge.distanceMeters <= 0 ||
          !edge.baseSpeedKph.isFinite ||
          edge.baseSpeedKph <= 0 ||
          !edge.trafficMultiplier.isFinite ||
          edge.trafficMultiplier <= 0) {
        throw const FormatException('Invalid road edge.');
      }
      _outgoing.putIfAbsent(edge.from, () => []).add(edge);
    }
    for (final edges in _outgoing.values) {
      edges.sort((first, second) => first.id.compareTo(second.id));
    }
  }

  factory RoadGraph.fromJson(Map<String, dynamic> json) {
    final nodes = (json['nodes'] as List).cast<Map<String, dynamic>>().map(
      (node) => RoadNode(
        node['id'] as String,
        (node['x'] as num).toDouble(),
        (node['y'] as num).toDouble(),
        node['districtId'] as String,
        RoadNodeKind.values.byName(node['kind'] as String),
      ),
    );
    final edges = (json['edges'] as List).cast<Map<String, dynamic>>().map(
      (edge) => RoadEdge(
        id: edge['id'] as String,
        from: edge['from'] as String,
        to: edge['to'] as String,
        distanceMeters: (edge['distanceMeters'] as num).toDouble(),
        baseSpeedKph: (edge['baseSpeedKph'] as num).toDouble(),
        trafficMultiplier: (edge['trafficMultiplier'] as num?)?.toDouble() ?? 1,
        isClosed: edge['isClosed'] as bool? ?? false,
        isRough: edge['isRough'] as bool? ?? false,
        allowedVehicleTags:
            (edge['allowedVehicleTags'] as List?)?.cast<String>().toSet() ?? {},
      ),
    );
    return RoadGraph(nodes, edges, layout: MapLayout.fromJson(json['layout']));
  }

  /// Returns this map with its roads replaced by [edges].
  RoadGraph withEdges(Iterable<RoadEdge> edges) =>
      RoadGraph(nodes.values, edges, layout: layout);

  final Map<String, RoadNode> nodes;
  final List<RoadEdge> edges;
  final MapLayout? layout;
  final _outgoing = <String, List<RoadEdge>>{};
  late final RoadNode depot;

  bool canServeDistrict(
    String districtId, {
    required double vehicleSpeedKph,
    required String vehicleTag,
  }) {
    final deliveries = nodes.values.where(
      (node) =>
          node.districtId == districtId && node.kind == RoadNodeKind.delivery,
    );
    return deliveries.isNotEmpty &&
        deliveries.every(
          (node) =>
              shortestPath(
                    depot.id,
                    node.id,
                    vehicleSpeedKph: vehicleSpeedKph,
                    vehicleTag: vehicleTag,
                  ) !=
                  null &&
              shortestPath(
                    node.id,
                    depot.id,
                    vehicleSpeedKph: vehicleSpeedKph,
                    vehicleTag: vehicleTag,
                  ) !=
                  null,
        );
  }

  List<RoadEdge>? shortestPath(
    String from,
    String to, {
    required double vehicleSpeedKph,
    required String vehicleTag,
    bool avoidRough = false,
  }) {
    if (!nodes.containsKey(from) ||
        !nodes.containsKey(to) ||
        !vehicleSpeedKph.isFinite ||
        vehicleSpeedKph <= 0) {
      return null;
    }
    final arrival = {from: 0.0};
    final previous = <String, RoadEdge>{};
    final queue = HeapPriorityQueue<({String node, double minutes})>((a, b) {
      final timeOrder = a.minutes.compareTo(b.minutes);
      return timeOrder == 0 ? a.node.compareTo(b.node) : timeOrder;
    })..add((node: from, minutes: 0));
    while (queue.isNotEmpty) {
      final current = queue.removeFirst();
      if (current.minutes != arrival[current.node]) continue;
      if (current.node == to) {
        final path = <RoadEdge>[];
        for (var node = to; node != from;) {
          final edge = previous[node]!;
          path.add(edge);
          node = edge.from;
        }
        return path.reversed.toList(growable: false);
      }
      for (final edge in _outgoing[current.node] ?? const <RoadEdge>[]) {
        if (edge.isClosed ||
            (avoidRough && edge.isRough) ||
            (edge.allowedVehicleTags.isNotEmpty &&
                !edge.allowedVehicleTags.contains(vehicleTag))) {
          continue;
        }
        final candidate = current.minutes + edge.minutesAt(vehicleSpeedKph);
        if (candidate >= (arrival[edge.to] ?? double.infinity)) continue;
        arrival[edge.to] = candidate;
        previous[edge.to] = edge;
        queue.add((node: edge.to, minutes: candidate));
      }
    }
    return null;
  }
}
