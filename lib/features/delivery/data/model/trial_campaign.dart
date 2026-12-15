import 'dart:math' as math;

import 'delivery_trial.dart';

enum TrialContract { receiving, express, pairing }

typedef _Stage = ({DeliveryTrial level, List<List<TrialPlace>> trips});

class TrialCampaign {
  static const authoredCount = 9;
  static const stageEnds = [30, 65, 105, 140, 180];
  static const chapterCount = 5;
  static const levelCount = 180;
  static const _reloadSeconds = 4.0;
  static const _load = 2;
  static final _generated = <int, _Stage>{};

  static DeliveryTrial level(int number) => number <= authoredCount
      ? DeliveryTrial.levels[number - 1]
      : _generated.putIfAbsent(number, () => _generate(number)).level;

  static TrialContract contract(int number) =>
      TrialContract.values[(number - authoredCount - 1) % 3];

  /// The life stage a level belongs to; levels after the story stay in the last stage.
  static int chapter(int number) {
    final index = stageEnds.indexWhere((end) => number <= end);
    return index < 0 ? chapterCount - 1 : index;
  }

  /// How many extra stops, closures and how little slack a generated level has, from 1 to 3.
  static int difficulty(int number) {
    if (number <= authoredCount) return 0;
    if (number <= 45) return (number - authoredCount - 1) ~/ 12 + 1;
    if (number > levelCount) return (number - levelCount - 1) % 10 < 4 ? 2 : 3;
    final stage = chapter(number);
    final first = firstLevel(stage);
    final position = (number - first) / (lastLevel(stage) - first + 1);
    return position < .34
        ? 1
        : position < .67
        ? 2
        : 3;
  }

  static int firstLevel(int chapter) =>
      chapter == 0 ? 1 : stageEnds[chapter - 1] + 1;

  static int lastLevel(int chapter) => stageEnds[chapter];

  static List<TrialPlace> firstTrip(int number) {
    return number <= authoredCount
        ? _authoredTrips[number - 1]
        : verifiedTrips(number).first;
  }

  /// The rehearsal used to validate a generated level. Hints reveal one trip.
  static List<List<TrialPlace>> verifiedTrips(int number) {
    level(number);
    return List.unmodifiable(
      _generated[number]!.trips.map(List<TrialPlace>.unmodifiable),
    );
  }

  /// The speed-medal time: when the validated rehearsal delivers the last parcel.
  static int? parSeconds(int number) => _pars.putIfAbsent(number, () {
    final stage = level(number);
    final trips = number <= authoredCount
        ? _authoredPlans[number - 1]
        : verifiedTrips(number);
    final run = _follow(stage, trips);
    return run.onTime == stage.parcels.length ? run.now.ceil() : null;
  });

  static final _pars = <int, int?>{};

  static const _authoredPlans = [
    [
      [TrialPlace.bakery],
    ],
    [
      [TrialPlace.bakery, TrialPlace.market],
      [TrialPlace.florist],
    ],
    [
      [TrialPlace.market, TrialPlace.bakery],
      [TrialPlace.clinic],
    ],
    [
      [TrialPlace.factory, TrialPlace.clinic],
      [TrialPlace.florist],
    ],
    [
      [TrialPlace.pier, TrialPlace.florist],
      [TrialPlace.market, TrialPlace.clinic],
    ],
    [
      [TrialPlace.factory, TrialPlace.clinic],
      [TrialPlace.bakery, TrialPlace.market],
      [TrialPlace.florist],
    ],
    [
      [TrialPlace.market, TrialPlace.pier],
    ],
    [
      [TrialPlace.bakery],
      [TrialPlace.florist, TrialPlace.market],
    ],
    [
      [TrialPlace.factory],
      [TrialPlace.clinic, TrialPlace.florist],
    ],
  ];

  static const _authoredTrips = [
    [TrialPlace.bakery],
    [TrialPlace.bakery, TrialPlace.market],
    [TrialPlace.market, TrialPlace.bakery],
    [TrialPlace.factory, TrialPlace.clinic],
    [TrialPlace.pier, TrialPlace.florist],
    [TrialPlace.factory, TrialPlace.clinic],
    [TrialPlace.market, TrialPlace.pier],
    [TrialPlace.bakery],
    [TrialPlace.factory, TrialPlace.clinic],
  ];

  static _Stage _generate(int number) {
    final random = _TrialRandom(number);
    final difficulty = TrialCampaign.difficulty(number);
    final kind = contract(number);
    for (var attempt = 0; attempt < 16; attempt++) {
      final candidate = _layout(number, difficulty, kind, random);
      final solved = _schedule(candidate, difficulty, kind);
      if (solved == null) continue;
      if (_deadlineFirst(solved.level, TrialRoute.detour).stars == 0 &&
          _deadlineFirst(solved.level, TrialRoute.shortcut).stars == 0) {
        return solved;
      }
    }
    // Keep the campaign accessible if a future rule invalidates these layouts.
    final authored = DeliveryTrial.levels[6 + kind.index];
    return (
      level: _withParcels(number, authored, authored.seconds, authored.parcels),
      trips: [_authoredTrips[authored.number - 1]],
    );
  }

  static _Stage _layout(
    int number,
    int difficulty,
    TrialContract kind,
    _TrialRandom random,
  ) {
    final west = 8 + random.nextInt(4);
    final east = 10 + random.nextInt(5);
    final north = 7 + random.nextInt(4);
    final south = 7 + random.nextInt(4);
    final places = [...TrialPlace.values];
    for (var index = places.length - 1; index > 0; index--) {
      final other = random.nextInt(index + 1);
      final place = places[index];
      places[index] = places[other];
      places[other] = place;
    }
    final [near, far, westTop, eastTop, westBottom, eastBottom] = places;
    final flipX = random.nextInt(2) == 0 ? 1 : -1;
    final flipY = random.nextInt(2) == 0 ? 1 : -1;
    TrialPoint point(int x, int y) => (x: x * flipX, y: y * flipY);
    TrialStreet street(String from, String to, {bool rough = false}) =>
        (from: from, to: to, rough: rough);

    final westFirst = random.nextInt(2) == 0;
    final outside = [
      if (westFirst) westTop else westBottom,
      if (westFirst) eastTop else eastBottom,
      if (westFirst) eastBottom else eastTop,
      if (westFirst) westBottom else westTop,
    ].take(difficulty + 1).toList();
    final trips = switch (kind) {
      TrialContract.receiving => <List<TrialPlace>>[
        [near, far],
      ],
      TrialContract.express => <List<TrialPlace>>[
        [near],
        [far, outside.removeAt(0)],
      ],
      TrialContract.pairing => <List<TrialPlace>>[
        [far, outside.removeAt(0)],
        [near, outside.removeAt(0)],
      ],
    };
    for (var index = 0; index < outside.length; index += _load) {
      trips.add(outside.skip(index).take(_load).toList());
    }
    final opensAt = ((2 * west + east) * .4).ceil() + 1;
    final parcels = [
      for (final place in trips.expand((trip) => trip))
        TrialParcel(
          place,
          150,
          opensAt: place == far && kind == TrialContract.receiving
              ? opensAt
              : 0,
          pickupAt: place == far && kind == TrialContract.express
              ? (west * .4).ceil() + 2
              : 0,
          fragile: place == near && kind == TrialContract.pairing,
        ),
    ];
    final sites = {
      near: point(-west - 3, 0),
      far: point(east + 3, 0),
      westTop: point(-west, -north - 3),
      eastTop: point(east, -north - 3),
      westBottom: point(-west, south + 3),
      eastBottom: point(east, south + 3),
    };
    final lotX = (east / 2).round();
    final lotW = (west / 2).round();
    return (
      level: DeliveryTrial(
        number: number,
        seconds: 150,
        parcels: parcels,
        goals: List.filled(3, parcels.length),
        points: {
          trialDepot: point(0, 0),
          near.name: point(-west, 0),
          far.name: point(east, 0),
          westTop.name: point(-west, -north),
          eastTop.name: point(east, -north),
          westBottom.name: point(-west, south),
          eastBottom.name: point(east, south),
          'northJunction': point(0, -north),
          'southJunction': point(0, south),
        },
        streets: [
          street(trialDepot, near.name),
          street(trialDepot, far.name, rough: kind == TrialContract.pairing),
          street(trialDepot, 'northJunction'),
          street(trialDepot, 'southJunction'),
          street(near.name, westTop.name),
          street(far.name, eastTop.name),
          street(westTop.name, 'northJunction'),
          street('northJunction', eastTop.name),
          street(near.name, westBottom.name),
          street(far.name, eastBottom.name),
          if (westFirst || difficulty == 3)
            street(westBottom.name, 'southJunction'),
          if (!westFirst || difficulty >= 2)
            street('southJunction', eastBottom.name),
        ],
        buildings: {
          for (final parcel in parcels) parcel.place: sites[parcel.place]!,
        },
        depotSite: point(3, 3),
        islands: [
          TrialIsland(
            0,
            0,
            2 * math.max<int>(west, east) + 12,
            2 * math.max<int>(north, south) + 12,
            [
              (-lotW * flipX, -4 * flipY),
              (lotX * flipX, -4 * flipY),
              (-lotW * flipX, 4 * flipY),
            ],
          ),
        ],
        gate: difficulty >= 2
            ? TrialGate(
                'northJunction',
                eastTop.name,
                13 + random.nextInt(5),
                difficulty == 3 ? 41 : 32,
              )
            : null,
      ),
      trips: trips,
    );
  }

  static _Stage? _schedule(
    _Stage candidate,
    int difficulty,
    TrialContract kind,
  ) {
    final level = candidate.level;
    final practice = _follow(level, candidate.trips);
    if (practice.onTime != level.parcels.length) return null;
    final deadlines = {
      for (final parcel in level.parcels)
        parcel.place:
            practice.arrivalOf(parcel)!.time.ceil() + 11 - difficulty * 2,
    };
    final first = candidate.trips.first;
    switch (kind) {
      case TrialContract.receiving:
        final far = first.last;
        deadlines[far] =
            practice.arrivalOf(level.parcels[1])!.time.ceil() + 5 - difficulty;
        deadlines[first.first] = deadlines[far]! + 1;
      case TrialContract.express:
        final far = candidate.trips[1].first;
        deadlines[far] =
            practice.arrivalOf(level.parcels[1])!.time.ceil() + 5 - difficulty;
      case TrialContract.pairing:
        final fragile = candidate.trips[1].first;
        deadlines[first.first] =
            practice.arrivalOf(level.parcels.first)!.time.ceil() + 2;
        deadlines[first.last] = math.max(
          deadlines[first.last]!,
          deadlines[fragile]! + 1,
        );
    }
    final parcels = [
      for (final parcel in level.parcels)
        TrialParcel(
          parcel.place,
          deadlines[parcel.place]!,
          fragile: parcel.fragile,
          opensAt: parcel.opensAt,
          pickupAt: parcel.pickupAt,
        ),
    ];
    final scheduled = _withParcels(
      level.number,
      level,
      deadlines.values.reduce(math.max) + 3,
      parcels,
    );
    if (_follow(scheduled, candidate.trips).stars != 3) return null;
    return (level: scheduled, trips: candidate.trips);
  }

  static DeliveryTrial _withParcels(
    int number,
    DeliveryTrial layout,
    int seconds,
    List<TrialParcel> parcels,
  ) => DeliveryTrial(
    number: number,
    seconds: seconds,
    parcels: parcels,
    goals: layout.goals,
    points: layout.points,
    streets: layout.streets,
    buildings: layout.buildings,
    islands: layout.islands,
    gate: layout.gate,
    depotSite: layout.depotSite,
  );

  static final _vehicles = <String, DeliveryTrial>{};

  /// [level] driven with [vehicle]: goals shrink by what that vehicle cannot deliver on time.
  static DeliveryTrial forVehicle(DeliveryTrial level, TrialVehicle vehicle) {
    if (vehicle == level.vehicle) return level;
    final key =
        '${level.number}-${level.hazard?.kind.name}-'
        '${level.hazard?.protected}-${level.parcels.map((p) => p.deadline).join()}-'
        '${vehicle.name}';
    return _vehicles.putIfAbsent(key, () {
      final draft = level.withVehicle(vehicle, level.goals);
      final plan = _plan(level.number);
      final merged = <List<TrialPlace>>[];
      for (final place in plan.expand((trip) => trip)) {
        if (merged.isEmpty || merged.last.length >= vehicle.capacity) {
          merged.add([]);
        }
        merged.last.add(place);
      }
      final best = [
        _follow(draft, plan).onTime,
        _follow(draft, merged).onTime,
        _follow(draft, [
          for (final trip in plan)
            for (final place in trip) [place],
        ]).onTime,
        _deadlineFirst(draft, TrialRoute.detour).onTime,
        _deadlineFirst(draft, TrialRoute.shortcut).onTime,
      ].reduce(math.max);
      final top = level.goals.last;
      final goals = best >= top
          ? level.goals
          : [for (final goal in level.goals) math.max(1, goal - (top - best))];
      return level.withVehicle(vehicle, goals);
    });
  }

  static final _hazards = <String, DeliveryTrial>{};

  /// Level [number] played under [kind]; [protected] applies the matching defense inside the level.
  static DeliveryTrial withHazard(
    int number,
    TrialHazardKind kind, {
    bool protected = false,
  }) => _hazards.putIfAbsent(
    '$number-${kind.name}-$protected',
    () => _hazard(number, kind, protected),
  );

  static List<List<TrialPlace>> _plan(int number) => number <= authoredCount
      ? _authoredPlans[number - 1]
      : verifiedTrips(number);

  static DeliveryTrial _hazard(int number, TrialHazardKind kind, bool shield) {
    final base = level(number);
    final plan = _plan(number);
    final random = _TrialRandom(number * 7 + kind.index + 1);
    final permanent = base.seconds + 1;
    final inner = [
      for (final street in base.streets)
        if (street.from != trialDepot && street.to != trialDepot)
          TrialGate(street.from, street.to, 0, permanent),
    ];
    List<TrialGate> pick(int count, int Function(int index) closes, int span) {
      final pool = [...inner];
      return [
        for (var index = 0; index < count && pool.isNotEmpty; index++)
          () {
            final street = pool.removeAt(random.nextInt(pool.length));
            final at = closes(index);
            return TrialGate(street.from, street.to, at, at + span);
          }(),
      ];
    }

    var parcels = base.parcels;
    int? soakAfter;
    switch (kind) {
      case TrialHazardKind.rain:
        soakAfter = _dryWindow(base, plan);
      case TrialHazardKind.heat when !shield:
        parcels = [
          for (final parcel in base.parcels)
            parcel.place == TrialPlace.bakery ||
                    parcel.place == TrialPlace.florist
                ? TrialParcel(
                    parcel.place,
                    parcel.deadline - 4,
                    fragile: parcel.fragile,
                    opensAt: parcel.opensAt,
                    pickupAt: parcel.pickupAt,
                  )
                : parcel,
        ];
      default:
        break;
    }
    final hazard = TrialHazard(kind, soakAfter: soakAfter, protected: shield);
    for (var attempt = 0; attempt < 12; attempt++) {
      final closures = switch (kind) {
        TrialHazardKind.flood => pick(
          shield ? 1 : 3,
          (index) => 8 + index * 10 + random.nextInt(4),
          permanent,
        ),
        TrialHazardKind.storm => pick(
          3,
          (index) => 4 + index * 9 + random.nextInt(5),
          14,
        ),
        TrialHazardKind.quake => pick(2, (_) => 0, permanent),
        _ => const <TrialGate>[],
      };
      final candidate = _rated(base, hazard, closures, parcels, plan);
      if (candidate != null) return candidate;
      if (kind != TrialHazardKind.flood &&
          kind != TrialHazardKind.storm &&
          kind != TrialHazardKind.quake) {
        break;
      }
    }
    return _rated(base, hazard, const [], parcels, plan) ??
        base.withHazard(hazard);
  }

  static int _dryWindow(DeliveryTrial level, List<List<TrialPlace>> plan) {
    final run = TrialRun(level);
    var longest = 0.0;
    for (final trip in plan) {
      for (final place in trip) {
        run.choose(level.parcels.firstWhere((parcel) => parcel.place == place));
      }
      final departure = run.now;
      _drive(run, TrialRoute.detour);
      final first = level.parcels.firstWhere(
        (parcel) => parcel.place == trip.first,
      );
      final arrival = run.arrivalOf(first);
      if (arrival != null) {
        longest = math.max(longest, arrival.time - departure);
      }
    }
    return longest.ceil() + 3;
  }

  static DeliveryTrial? _rated(
    DeliveryTrial base,
    TrialHazard hazard,
    List<TrialGate> closures,
    List<TrialParcel> parcels,
    List<List<TrialPlace>> plan,
  ) {
    final draft = base.withHazard(hazard, closures: closures, parcels: parcels);
    final finalRoads = draft.graph.withEdges(
      draft.graph.edges.where(
        (edge) => !closures.any(
          (closure) => closure.opensAt > base.seconds && closure.matches(edge),
        ),
      ),
    );
    for (final parcel in parcels) {
      if (finalRoads.shortestPath(
            trialDepot,
            parcel.id,
            vehicleSpeedKph: 36,
            vehicleTag: 'van',
          ) ==
          null) {
        return null;
      }
    }
    final solo = [
      for (final trip in plan)
        for (final place in trip) [place],
    ];
    final best = math.max(
      _follow(draft, plan).onTime,
      _follow(draft, solo).onTime,
    );
    if (best == 0) return null;
    return base.withHazard(
      hazard,
      closures: closures,
      parcels: parcels,
      goals: [math.max(1, best - 2), math.max(1, best - 1), best],
    );
  }

  static TrialRun _follow(DeliveryTrial level, List<List<TrialPlace>> trips) {
    final run = TrialRun(level);
    for (final trip in trips) {
      for (final place in trip) {
        run.choose(level.parcels.firstWhere((parcel) => parcel.place == place));
      }
      _drive(run, TrialRoute.detour);
    }
    return run;
  }

  static TrialRun _deadlineFirst(DeliveryTrial level, TrialRoute route) {
    final run = TrialRun(level);
    while (!run.finished) {
      final available =
          level.parcels
              .where(
                (parcel) =>
                    run.arrivalOf(parcel) == null && parcel.pickupAt <= run.now,
              )
              .toList()
            ..sort((a, b) => a.deadline.compareTo(b.deadline));
      if (available.isEmpty) {
        if (!run.started) break;
        run.advance(1);
        continue;
      }
      for (final parcel in available.take(run.capacity)) {
        run.choose(parcel);
      }
      _drive(run, route);
    }
    return run;
  }

  static void _drive(TrialRun run, TrialRoute route) {
    run.dispatch();
    while (!run.finished && !run.atDepot) {
      if (run.fork != null) run.selectRoute(route);
      run.advance(.25);
    }
    run.advance(_reloadSeconds);
  }
}

/// Fixed sequence so saves resolve to the same layout across runtimes.
class _TrialRandom {
  _TrialRandom(int number) : _state = number * 103_099;

  int _state;

  int nextInt(int limit) {
    _state = (_state * 48_271) % 2_147_483_647;
    return _state % limit;
  }
}
