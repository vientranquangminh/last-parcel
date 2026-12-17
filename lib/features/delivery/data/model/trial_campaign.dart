import 'dart:math' as math;

import 'delivery_trial.dart';
import 'trial_drawn_challenges.dart';

part 'trial_drawn_schedule.dart';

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

  /// Account for the last few metres on hand-drawn routes and the new layouts.
  static int? drawnParSeconds(int number) => switch (number) {
    5 => 40,
    7 => 16,
    10 => 52,
    11 => 66,
    _ when number > 11 => _drawnScheduleFor(
      forVehicle(level(number), TrialVehicle.scooter),
    ).medal,
    _ => parSeconds(number),
  };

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
      [TrialPlace.market, TrialPlace.clinic],
      [TrialPlace.bakery],
    ],
    [
      [TrialPlace.clinic, TrialPlace.factory],
      [TrialPlace.florist],
    ],
    [
      [TrialPlace.pier, TrialPlace.florist],
      [TrialPlace.market, TrialPlace.clinic],
    ],
    [
      [TrialPlace.factory, TrialPlace.clinic],
      [TrialPlace.bakery, TrialPlace.florist],
      [TrialPlace.market],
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
      trips: _authoredPlans[authored.number - 1],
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
        [outside.removeAt(0), far],
      ],
      TrialContract.pairing => <List<TrialPlace>>[
        [outside.removeAt(0), far],
        [near, outside.removeAt(0)],
      ],
    };
    final oversized = kind == TrialContract.pairing && difficulty >= 2
        ? outside.removeLast()
        : null;
    for (var index = 0; index < outside.length; index += _load) {
      trips.add(outside.skip(index).take(_load).toList());
    }
    if (oversized != null) trips.add([oversized]);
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
          slots:
              place == oversized ||
                  (place == near && kind == TrialContract.express)
              ? 2
              : 1,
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
    final trips = candidate.trips;
    var level = candidate.level;
    if (kind != TrialContract.receiving) {
      final trip = trips[kind == TrialContract.express ? 1 : 0];
      final timed = trip.last;
      final warmup = _follow(level, trips);
      final stop = level.parcels.firstWhere((parcel) => parcel.place == timed);
      final arrival = warmup.arrivalOf(stop);
      if (arrival == null) return null;
      final opens = arrival.time.ceil() + 1;
      level = level.copyWith(
        parcels: [
          for (final parcel in level.parcels)
            parcel == stop
                ? parcel.withDeadline(parcel.deadline, opensAt: opens)
                : parcel,
        ],
      );
    }
    final practice = _follow(level, trips);
    if (practice.onTime != level.parcels.length) return null;
    final deadlines = {
      for (final parcel in level.parcels)
        parcel.place:
            practice.arrivalOf(parcel)!.time.ceil() + 11 - difficulty * 2,
    };
    final trip = trips[kind == TrialContract.express ? 1 : 0];
    final timed = trip.last;
    final mate = trip.first;
    final timedParcel = level.parcels.firstWhere(
      (parcel) => parcel.place == timed,
    );
    deadlines[timed] =
        practice.arrivalOf(timedParcel)!.time.ceil() +
        (kind == TrialContract.receiving ? 5 - difficulty : 2);
    deadlines[mate] = deadlines[timed]! + 1;
    final parcels = [
      for (final parcel in level.parcels)
        parcel.withDeadline(deadlines[parcel.place]!),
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

  static final _vehicles = Expando<Map<TrialVehicle, DeliveryTrial>>();
  static final _solutions = Expando<List<List<TrialPlace>>>();
  static final _hazards =
      <(int, TrialHazardKind, bool, TrialVehicle), DeliveryTrial>{};
  static const _probeSeconds = 300;
  static const _permanentClosure = 1 << 30;
  // Check normal and accelerated frame steps as well as the generator's step.
  static const _rehearsalSteps = [.032, .096, .25];

  /// A playable rehearsal for the displayed vehicle, rules and deadlines.
  static List<List<TrialPlace>> solutionFor(DeliveryTrial level) =>
      _solutions[level] ?? _plan(level.number);

  /// A useful opening for the actual campaign map and vehicle.
  static List<TrialPlace> openingHint(DeliveryTrial level) =>
      _drawnOpenings[level] ??
      switch (level.number) {
        3 => const [TrialPlace.market],
        4 => const [TrialPlace.clinic],
        5 when level.vehicle.capacity <= 2 => const [
          TrialPlace.pier,
          TrialPlace.florist,
        ],
        5 => const [TrialPlace.market],
        6 || 9 || 11 => const [TrialPlace.factory],
        8 || 10 => const [TrialPlace.bakery],
        _ => solutionFor(level).first,
      };

  /// Schedule for this vehicle while preserving the level's delivery goals.
  static DeliveryTrial forVehicle(DeliveryTrial level, TrialVehicle vehicle) {
    final hazard = level.hazard;
    if (hazard != null) {
      return withHazard(
        level.number,
        hazard.kind,
        protected: hazard.protected,
        vehicle: vehicle,
      );
    }
    final vehicles = _vehicles[level] ??= {};
    return vehicles.putIfAbsent(
      vehicle,
      () => _rate(_vehicleSchedule(level, vehicle), _plan(level.number))!,
    );
  }

  static final _drawnOpenings = Expando<List<TrialPlace>>();
  static final _drawnSchedules = Expando<_VerifiedStroke>();
  static _VerifiedStroke _drawnScheduleFor(DeliveryTrial level) =>
      _drawnSchedules[level] ??= _drawnSchedule(level);

  /// The generated route used to verify the drawing engine's level timing.
  static List<String> drawnRehearsal(DeliveryTrial level) =>
      _drawnScheduleFor(level).nodes;

  /// Use the drawing campaign schedule and the new authored maps where available.
  static DeliveryTrial forDrawnRoute(DeliveryTrial level) {
    if (level.number > 11) return _drawnScheduleFor(level).level;
    final challenge = drawnChallenge(level.number, level.vehicle);
    if (challenge != null) return challenge;
    if (level.number != 6) return level;
    // A two-slot load may have to pass a stop and visit it after reloading.
    return level.copyWith(
      parcels: [
        for (final parcel in level.parcels)
          if (parcel.place == TrialPlace.florist && parcel.deadline < 53)
            parcel.withDeadline(53)
          else
            parcel,
      ],
    );
  }

  static DeliveryTrial _vehicleSchedule(
    DeliveryTrial level,
    TrialVehicle vehicle,
  ) {
    if (level.vehicle == vehicle) return level;
    if (level.number <= authoredCount) return level.copyWith(vehicle: vehicle);
    // Preserve generated receiving windows relative to travel time. Extending
    // only a single missed deadline can reverse the order the puzzle teaches.
    int scale(int time) => (time * level.vehicle.speed / vehicle.speed).ceil();
    return level.copyWith(
      vehicle: vehicle,
      seconds: scale(level.seconds),
      parcels: [
        for (final parcel in level.parcels)
          parcel.withDeadline(
            scale(parcel.deadline),
            opensAt: scale(parcel.opensAt),
          ),
      ],
    );
  }

  /// Apply the disaster and validate it with the vehicle used in the actual run.
  static DeliveryTrial withHazard(
    int number,
    TrialHazardKind kind, {
    bool protected = false,
    TrialVehicle vehicle = TrialVehicle.scooter,
  }) => _hazards.putIfAbsent((
    number,
    kind,
    protected,
    vehicle,
  ), () => _hazard(number, kind, protected, vehicle));

  static List<List<TrialPlace>> _plan(int number) => number <= authoredCount
      ? _authoredPlans[number - 1]
      : verifiedTrips(number);

  static List<List<TrialPlace>> _solo(List<List<TrialPlace>> plan) => [
    for (final place in plan.expand((trip) => trip)) [place],
  ];

  static DeliveryTrial _hazard(
    int number,
    TrialHazardKind kind,
    bool shield,
    TrialVehicle vehicle,
  ) {
    final base = level(number);
    final plan = _plan(number);
    final random = _TrialRandom(number * 7 + kind.index + 1);
    final inner = [
      for (final street in base.streets)
        if (street.from != trialDepot && street.to != trialDepot)
          TrialGate(street.from, street.to, 0, _permanentClosure),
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

    final plain = base.copyWith(vehicle: vehicle);
    final soakAfter = kind == TrialHazardKind.rain
        ? _dryWindow(plain.copyWith(seconds: _probeSeconds), _solo(plan))
        : null;
    final parcels = [
      for (final parcel in base.parcels)
        if (kind == TrialHazardKind.heat &&
            !shield &&
            (parcel.place == TrialPlace.bakery ||
                parcel.place == TrialPlace.florist))
          parcel.withDeadline(parcel.deadline - 4)
        else
          parcel,
    ];
    final hazard = TrialHazard(kind, soakAfter: soakAfter, protected: shield);
    final count = parcels.length;
    final draft = plain.copyWith(
      hazard: hazard,
      parcels: parcels,
      goals: [math.max(1, count - 2), math.max(1, count - 1), count],
    );

    for (var attempt = 0; attempt < 12; attempt++) {
      final closures = switch (kind) {
        TrialHazardKind.flood => pick(
          shield ? 1 : 3,
          (index) => 8 + index * 10 + random.nextInt(4),
          _permanentClosure,
        ),
        TrialHazardKind.storm => pick(
          3,
          (index) => 4 + index * 9 + random.nextInt(5),
          14,
        ),
        TrialHazardKind.quake => pick(2, (_) => 0, _permanentClosure),
        _ => const <TrialGate>[],
      };
      final candidate = draft.copyWith(closures: closures);
      final finalRoads = draft.graph.withEdges(
        draft.graph.edges.where(
          (edge) => !closures.any(
            (closure) =>
                closure.opensAt >= _permanentClosure && closure.matches(edge),
          ),
        ),
      );
      if (parcels.every(
        (parcel) =>
            finalRoads.shortestPath(
              trialDepot,
              parcel.id,
              vehicleSpeedKph: 36,
              vehicleTag: 'van',
            ) !=
            null,
      )) {
        if (_rate(candidate, plan) case final verified?) return verified;
      }
      if (closures.isEmpty) break;
    }
    return _rate(draft, plan)!;
  }

  static int _dryWindow(DeliveryTrial level, List<List<TrialPlace>> solo) {
    final run = TrialRun(level);
    var longest = 0.0;
    for (final trip in solo) {
      final parcel = level.parcels.firstWhere((p) => p.place == trip.single);
      _waitForPickup(run, [parcel]);
      run.choose(parcel);
      final departure = run.now;
      _drive(run, TrialRoute.detour);
      final arrival = run.arrivalOf(parcel);
      if (arrival != null) {
        longest = math.max(longest, arrival.time - departure);
      }
    }
    return longest.ceil() + 3;
  }

  /// Keep a rehearsal that delivers everything intact, then give only its
  /// late stops extra time. The probe relaxes the clock, so it can measure
  /// arrivals beyond the old buzzer without removing any road or cargo rules.
  static DeliveryTrial? _rate(
    DeliveryTrial draft,
    List<List<TrialPlace>> plan,
  ) {
    final probe = draft.copyWith(
      seconds: math.max(draft.seconds, _probeSeconds),
    );
    final solo = _solo(plan);
    final packed = <List<TrialPlace>>[];
    var remainingSlots = 0;
    for (final place in solo.map((trip) => trip.single)) {
      final parcel = draft.parcels.firstWhere(
        (parcel) => parcel.place == place,
      );
      if (remainingSlots < parcel.slots) {
        packed.add([]);
        remainingSlots = draft.vehicle.capacity;
      }
      packed.last.add(place);
      remainingSlots -= parcel.slots;
    }
    int? bestCost;
    DeliveryTrial? best;
    List<List<TrialPlace>>? witness;
    for (final trips in [plan, packed, solo]) {
      final runs = [
        for (final step in _rehearsalSteps)
          _follow(probe, trips, waitForPickups: true, step: step),
      ];
      final arrivals = [
        for (final parcel in probe.parcels)
          runs.map((run) => run.arrivalOf(parcel)).toList(),
      ];
      if (arrivals.any(
        (stops) => stops.any((stop) => stop == null || stop.damaged),
      )) {
        continue;
      }
      final latest = arrivals
          .map((stops) => stops.map((stop) => stop!.time).reduce(math.max))
          .toList();
      final parcels = [
        for (final (index, parcel) in draft.parcels.indexed)
          if (latest[index] > parcel.deadline)
            parcel.withDeadline(latest[index].ceil() + 2)
          else
            parcel,
      ];
      final seconds = math.max(
        draft.seconds,
        parcels.map((parcel) => parcel.deadline).reduce(math.max),
      );
      final cost = parcels.indexed.fold<int>(
        seconds - draft.seconds,
        (sum, entry) =>
            sum + entry.$2.deadline - draft.parcels[entry.$1].deadline,
      );
      if (bestCost != null && cost >= bestCost) continue;
      final candidate = cost == 0
          ? draft
          : draft.copyWith(seconds: seconds, parcels: parcels);
      if (_rehearsalSteps.any(
        (step) =>
            _follow(
              candidate,
              trips,
              waitForPickups: true,
              step: step,
            ).onTime !=
            parcels.length,
      )) {
        continue;
      }
      bestCost = cost;
      best = candidate;
      witness = trips;
      if (cost == 0) break;
    }
    if (best != null) {
      _solutions[best] = List.unmodifiable(
        witness!.map(List<TrialPlace>.unmodifiable),
      );
    }
    return best;
  }

  static void _waitForPickup(TrialRun run, List<TrialParcel> parcels) {
    final pickup = parcels.map((parcel) => parcel.pickupAt).reduce(math.max);
    if (pickup > run.now) run.advance(pickup - run.now);
  }

  static TrialRun _follow(
    DeliveryTrial level,
    List<List<TrialPlace>> trips, {
    bool waitForPickups = false,
    double step = .25,
  }) {
    final run = TrialRun(level);
    for (final trip in trips) {
      final parcels = [
        for (final place in trip)
          level.parcels.firstWhere((parcel) => parcel.place == place),
      ];
      if (waitForPickups) _waitForPickup(run, parcels);
      for (final parcel in parcels) {
        run.choose(parcel);
      }
      _drive(run, TrialRoute.detour, step: step);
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

  static void _drive(TrialRun run, TrialRoute route, {double step = .25}) {
    run.dispatch();
    while (!run.finished && !run.atDepot) {
      if (run.fork != null) run.selectRoute(route);
      run.advance(step);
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
