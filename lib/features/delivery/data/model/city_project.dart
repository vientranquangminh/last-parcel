import 'road_graph.dart';

/// A road the player can build with coins to shorten future routes.
enum CityProject {
  greenway(
    price: 180,
    from: 'south',
    to: 'park',
    distanceMeters: 2400,
    baseSpeedKph: 25,
    vehicleTags: {'bicycle', 'scooter'},
  );

  const CityProject({
    required this.price,
    required this.from,
    required this.to,
    required this.distanceMeters,
    required this.baseSpeedKph,
    required this.vehicleTags,
  });

  final int price;
  final String from;
  final String to;
  final double distanceMeters;
  final double baseSpeedKph;
  final Set<String> vehicleTags;

  /// Returns the ids of the two one-way edges this project adds.
  List<String> get edgeIds => ['$name-$from-$to', '$name-$to-$from'];

  /// Returns the project that built [edgeId], if any.
  static CityProject? forEdge(String edgeId) {
    for (final project in values) {
      if (project.edgeIds.contains(edgeId)) return project;
    }
    return null;
  }

  /// Returns [graph] with this project's two road edges added.
  RoadGraph addTo(RoadGraph graph) => RoadGraph(graph.nodes.values, [
    ...graph.edges.where((edge) => !edgeIds.contains(edge.id)),
    for (final (id, a, b) in [(edgeIds[0], from, to), (edgeIds[1], to, from)])
      RoadEdge(
        id: id,
        from: a,
        to: b,
        distanceMeters: distanceMeters,
        baseSpeedKph: baseSpeedKph,
        allowedVehicleTags: vehicleTags,
      ),
  ]);
}

/// Returns [graph] with every road in [projects] built.
RoadGraph withCityProjects(RoadGraph graph, Set<CityProject> projects) {
  var built = graph;
  for (final project in CityProject.values) {
    if (projects.contains(project)) built = project.addTo(built);
  }
  return built;
}

/// A trip that a city project shortens for one vehicle.
typedef ProjectSaving = ({String nodeId, double before, double after});

/// Returns the depot trip that [project] shortens most for the vehicle.
ProjectSaving? bestProjectSaving(
  RoadGraph graph,
  CityProject project, {
  required double vehicleSpeedKph,
  required String vehicleTag,
  required Iterable<String> destinations,
}) {
  double? minutes(RoadGraph roads, String to) {
    final out = roads.shortestPath(
      roads.depot.id,
      to,
      vehicleSpeedKph: vehicleSpeedKph,
      vehicleTag: vehicleTag,
    );
    if (out == null) return null;
    return out.fold<double>(
      0,
      (total, edge) => total + edge.minutesAt(vehicleSpeedKph),
    );
  }

  final built = project.addTo(graph);
  ProjectSaving? best;
  for (final nodeId in destinations) {
    final before = minutes(graph, nodeId);
    final after = minutes(built, nodeId);
    if (before == null || after == null || after >= before - .5) continue;
    if (best == null || before - after > best.before - best.after) {
      best = (nodeId: nodeId, before: before, after: after);
    }
  }
  return best;
}
