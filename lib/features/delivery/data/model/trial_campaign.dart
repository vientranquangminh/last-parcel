import 'dart:math' as math;

import 'delivery_trial.dart';

enum TrialContract { receiving, express, pairing }

typedef _Stage = ({DeliveryTrial level, List<List<TrialPlace>> trips});

class TrialCampaign {
  static const authoredCount = 9;
  static const levelsPerChapter = 12;
  static const chapterCount = 4;
  static const levelCount = authoredCount + levelsPerChapter * 3;
  static const _reloadSeconds = 4.0;
  static final _generated = <int, _Stage>{};

  static DeliveryTrial level(int number) => number <= authoredCount
      ? DeliveryTrial.levels[number - 1]
      : _generated.putIfAbsent(number, () => _generate(number)).level;

  static TrialContract contract(int number) =>
      TrialContract.values[(number - authoredCount - 1) % 3];

  static int chapter(int number) => number <= authoredCount
      ? 0
      : (number - authoredCount - 1) ~/ levelsPerChapter + 1;

  static int firstLevel(int chapter) =>
      chapter == 0 ? 1 : authoredCount + (chapter - 1) * levelsPerChapter + 1;

  static int lastLevel(int chapter) =>
      chapter == chapterCount - 1 ? levelCount : firstLevel(chapter + 1) - 1;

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
    final difficulty = chapter(number);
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
    for (var index = 0; index < outside.length; index += TrialRun.capacity) {
      trips.add(outside.skip(index).take(TrialRun.capacity).toList());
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
      for (final parcel in available.take(TrialRun.capacity)) {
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
