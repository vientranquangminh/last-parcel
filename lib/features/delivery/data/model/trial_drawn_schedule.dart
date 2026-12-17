part of 'trial_campaign.dart';

/// The campaign's later maps give every address a short dedicated drop-off road.
/// Through traffic can pass a junction without taking that address' parcel.
DeliveryTrial _expandDrawingMap(DeliveryTrial base) {
  final growth = switch (TrialCampaign.chapter(base.number)) {
    0 => 1.0,
    1 => 1.12,
    2 => 1.24,
    3 => 1.32,
    _ => 1.40,
  };
  int scale(int value) => (value * growth).round();
  TrialPoint scaled(TrialPoint p) => (x: scale(p.x), y: scale(p.y));
  final byId = {for (final parcel in base.parcels) parcel.id: parcel.place};
  String junction(String id) => byId.containsKey(id) ? '${id}Curb' : id;
  final points = {
    for (final MapEntry(key: id, value: point) in base.points.entries)
      junction(id): scaled(point),
  };
  final buildings = <TrialPlace, TrialPoint>{};
  final streets = <TrialStreet>[
    for (final road in base.streets)
      (from: junction(road.from), to: junction(road.to), rough: road.rough),
  ];
  for (final MapEntry(key: id, value: place) in byId.entries) {
    final curb = points[junction(id)]!;
    final original = base.points[id]!;
    final site = base.buildings[place]!;
    final dx = (site.x - original.x).abs();
    final dy = (site.y - original.y).abs();
    final x = dx >= dy ? (site.x - original.x).sign : 0;
    final y = dx < dy ? (site.y - original.y).sign : 0;
    points[id] = (x: curb.x + x * 2, y: curb.y + y * 2);
    buildings[place] = (x: curb.x + x * 5, y: curb.y + y * 5);
    streets.add((from: junction(id), to: id, rough: false));
  }
  TrialGate gate(TrialGate value) => TrialGate(
    junction(value.from),
    junction(value.to),
    value.closesAt,
    math.min(value.opensAt, value.closesAt + 24),
  );
  return DeliveryTrial(
    number: base.number,
    seconds: base.seconds,
    parcels: base.parcels,
    goals: base.goals,
    points: points,
    streets: streets,
    buildings: buildings,
    islands: [
      for (final island in base.islands)
        TrialIsland(
          scale(island.x),
          scale(island.y),
          scale(island.width) + 5,
          scale(island.height) + 5,
          [for (final (x, y) in island.lots) (scale(x), scale(y))],
        ),
    ],
    gate: base.gate == null ? null : gate(base.gate!),
    depotSite: base.depotSite == null ? null : scaled(base.depotSite!),
    closures: base.closures.map(gate).toList(),
    hazard: base.hazard,
    vehicle: base.vehicle,
  );
}

typedef _VerifiedStroke = ({
  DeliveryTrial level,
  List<String> nodes,
  int medal,
});

/// Verify the exact stroke engine, then set a deadline around a real arrival.
/// The route stays private to the rehearsal and only its opening is used as a hint.
_VerifiedStroke _drawnSchedule(DeliveryTrial base) {
  final layout = _expandDrawingMap(base);
  final intended = TrialCampaign.solutionFor(base).expand((load) => load);
  final orders = [
    for (final place in intended)
      layout.parcels.firstWhere((p) => p.place == place),
  ];
  final trips = <List<TrialParcel>>[];
  var available = 0;
  for (final parcel in orders) {
    if (trips.isEmpty ||
        available < parcel.slots ||
        (parcel.pickupAt > 0 && trips.last.isNotEmpty)) {
      trips.add([]);
      available = layout.vehicle.capacity;
    }
    trips.last.add(parcel);
    available -= parcel.slots;
  }
  final normal = layout.hazard;
  final probe = layout.copyWith(
    seconds: 480,
    hazard: normal == null ? null : TrialHazard(normal.kind, protected: true),
  );
  for (final plan in [
    trips,
    orders.map((p) => [p]).toList(),
  ]) {
    final nodes = <String>[];
    var connected = true;
    for (final (index, trip) in plan.indexed) {
      var from = trialDepot;
      final fragile = trip.any((p) => p.fragile);
      final targets = [
        ...trip.map((p) => p.id),
        if (index < plan.length - 1) trialDepot,
      ];
      for (final to in targets) {
        final roads = probe.path(from, to, 300, safe: fragile);
        if (roads.isEmpty) {
          connected = false;
          break;
        }
        nodes.addAll(roads.map((road) => road.to));
        from = to;
      }
      if (!connected) break;
    }
    if (!connected) continue;
    final run = TrialRun(probe, drawRoute: true);
    if (!nodes.every((id) => run.drawToPoint(probe.points[id]!)) ||
        !run.canDispatch) {
      continue;
    }
    final opening = run.drawingLoads.first.map((parcel) => parcel.place);
    run
      ..dispatch()
      ..advance(480);
    if (probe.parcels.any(
      (p) => run.arrivalOf(p) == null || run.arrivalOf(p)!.damaged,
    )) {
      continue;
    }
    final slack = 10 - TrialCampaign.difficulty(base.number) * 2;
    final latest = run.now.ceil();
    final soak = layout.parcels.fold(
      0,
      (max, p) =>
          math.max(max, (run.arrivalOf(p)!.time - run.loadedAt(p)!).ceil()),
    );
    final level = layout.copyWith(
      seconds: latest + slack + 2,
      parcels: [
        for (final p in layout.parcels)
          p.withDeadline(run.arrivalOf(p)!.time.ceil() + slack),
      ],
      hazard: normal?.soakAfter == null
          ? null
          : TrialHazard(
              normal!.kind,
              protected: normal.protected,
              soakAfter: math.max(normal.soakAfter!, soak + 2),
            ),
    );
    TrialCampaign._drawnOpenings[level] = List.unmodifiable(opening);
    return (level: level, nodes: List.unmodifiable(nodes), medal: latest + 1);
  }
  throw StateError(
    'No drawn rehearsal for level ${base.number} with ${base.vehicle.name}',
  );
}
