import 'package:flutter_template/features/delivery/data/model/delivery_trial.dart';
import 'package:flutter_template/features/delivery/data/model/trial_campaign.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void dispatch(TrialRun run, Iterable<int> indexes) {
    for (final index in indexes) {
      run.choose(run.level.parcels[index]);
    }
    run.dispatch();
  }

  test('a short touch can round a junction but cannot cross a block', () {
    final run = TrialRun(TrialCampaign.level(1), drawRoute: true);
    const approach = (x: -2, y: 3);
    const exit = (x: 0, y: 1);
    expect(run.drawToPoint(approach), isTrue);
    expect(run.drawToPoint(exit, softenCorner: true), isTrue);
    expect(run.drawingEnd, exit);
    final drawn = run.trail.whereType<TrialStrokeEdge>();
    expect(drawn.expand((section) => section.points), contains((x: 0, y: 3)));

    final blocked = TrialRun(TrialCampaign.level(1), drawRoute: true);
    final bakery = blocked.level.points['bakery']!;
    expect(blocked.drawToPoint(bakery, softenCorner: true), isFalse);
    expect(blocked.drawingEnd, isNot(bakery));
    expect(blocked.canDispatch, isFalse);
  });

  test(
    'all nine maps use horizontal or vertical roads and landlocked stops',
    () {
      expect(DeliveryTrial.levels, hasLength(9));
      for (final level in DeliveryTrial.levels) {
        expect(
          level.points.keys.every((id) => level.districtOf(id) >= 0),
          isTrue,
        );
        expect(
          level.buildings.keys.toSet(),
          level.parcels.map((p) => p.place).toSet(),
        );
        for (final parcel in level.parcels) {
          final curb = level.points[parcel.id]!;
          final building = level.buildings[parcel.place]!;
          expect((curb.x == building.x) != (curb.y == building.y), isTrue);
          final island = level.islands[level.districtOf(parcel.id)];
          expect((building.x - island.x).abs() * 2, lessThan(island.width));
          expect((building.y - island.y).abs() * 2, lessThan(island.height));
        }
        for (final edge in level.graph.edges) {
          final a = level.points[edge.from]!;
          final b = level.points[edge.to]!;
          expect(
            (a.x == b.x) != (a.y == b.y),
            isTrue,
            reason: '${level.number}: ${edge.id}',
          );
        }
      }
    },
  );

  test('each original level has a gold route with four seconds to reload', () {
    for (final level in DeliveryTrial.levels.take(6)) {
      final run = TrialRun(level);
      for (final (index, trip) in TrialCampaign.solutionFor(level).indexed) {
        if (index > 0) {
          run.advance(4);
          expect(
            run.atDepot,
            isTrue,
            reason: 'level ${level.number} trip $index',
          );
        }
        dispatch(
          run,
          trip.map(
            (place) =>
                level.parcels.indexWhere((parcel) => parcel.place == place),
          ),
        );
        while (!run.atDepot && !run.finished) {
          if (run.fork != null) run.selectRoute(TrialRoute.detour);
          run.advance(.25);
        }
      }
      expect(run.stars, 3, reason: 'level ${level.number} gold route');
    }
  });

  test('Trials use a constant paved speed and slow down on rough roads', () {
    final harbor = DeliveryTrial.levels[4];
    final edges = {for (final edge in harbor.graph.edges) edge.id: edge};
    final bridge = edges['depot-pier']!;
    final curbLink = edges['pier-eastJunction']!;
    final paved = edges['eastJunction-florist']!;
    final rough = edges['eastBank-eastJunction']!;

    expect(
      trialSeconds(bridge) / trialSeconds(curbLink),
      closeTo(13 / 3, .001),
    );
    expect(paved.distanceMeters, rough.distanceMeters);
    expect(trialSeconds(rough), greaterThan(trialSeconds(paved)));

    final pier = harbor.points['pier']!;
    final site = harbor.buildings[TrialPlace.pier]!;
    expect(site.x, pier.x);
    expect(site.y, isNot(pier.y));
  });

  test(
    'the drawbridge rewards crossing first with the same orders and clock',
    () {
      final level = DeliveryTrial.levels[2];
      final nearFirst = TrialRun(level);
      dispatch(nearFirst, [2]);
      nearFirst.advance(12);
      expect(nearFirst.atDepot, isTrue);
      expect(level.gate!.blocks(nearFirst.now), isTrue);
      dispatch(nearFirst, [0, 1]);
      expect(nearFirst.active!.to, 'westBank');
      nearFirst.advance(60);
      expect(
        nearFirst.arrivalOf(level.parcels.first)!.time,
        closeTo(22.4, .001),
      );
      expect(nearFirst.arrivalOf(level.parcels[1])!.time, closeTo(24.4, .001));
      expect(nearFirst.stars, 0);
    },
  );

  test('the entire drawbridge level runs from one dispatch', () {
    final level = TrialCampaign.forVehicle(
      TrialCampaign.level(3),
      TrialVehicle.rentedScooter,
    );
    final [market, bakery, clinic] = level.parcels;
    final run = TrialRun(level, drawRoute: true);
    expect(run.planningClockStopped, isTrue);
    expect(run.drawToPoint(level.points['eastBank']!), isFalse);
    expect(run.canDispatch, isFalse);
    for (final stop in [
      market.id,
      trialDepot,
      clinic.id,
      trialDepot,
      'westBank',
      'eastBank',
      market.id,
      bakery.id,
    ]) {
      run.beginDrawingStroke();
      expect(run.drawToPoint(level.points[stop]!), isTrue);
    }

    final forecast = run.plannedTrip.arrivals;
    expect(run.drawingOrders, [market, clinic, bakery]);
    expect(forecast.values, hasLength(3));
    run.undoDrawing();
    expect(run.canDispatch, isFalse);
    expect(run.drawToPoint(level.points[bakery.id]!), isTrue);
    run.dispatch();
    expect(run.cargo, [market]);
    run.advance(18);
    expect(run.atDepot, isFalse);
    expect(run.planningClockStopped, isFalse);
    expect(run.arrivalOf(clinic)?.onTime(clinic), isTrue);
    run.advance(level.seconds.toDouble());

    expect(run.stars, 3);
    for (final parcel in level.parcels) {
      expect(
        run.arrivalOf(parcel)?.time,
        closeTo(forecast[parcel]!.time, .0001),
      );
    }
  });

  test('a drawn route resumes automatically after a closed bridge', () {
    final level = TrialCampaign.forVehicle(
      TrialCampaign.level(3),
      TrialVehicle.rentedScooter,
    );
    final [market, bakery, clinic] = level.parcels;
    final run = TrialRun(level, drawRoute: true);
    for (final stop in [
      'westBank',
      'eastBank',
      market.id,
      trialDepot,
      clinic.id,
      trialDepot,
      market.id,
      bakery.id,
    ]) {
      expect(run.drawToPoint(level.points[stop]!), isTrue);
    }
    expect(run.plannedTrip.roadWaitSeconds, 20);
    final forecast = run.plannedTrip.arrivals;
    run
      ..dispatch()
      ..advance(14);
    expect(run.node, market.id);
    expect(run.active, isNull);
    expect(run.roadOpensAt, 31);
    expect(run.atDepot, isFalse);
    run.advance(18);
    expect(run.active, isA<TrialStrokeEdge>());
    expect(run.edgeProgress, greaterThan(0));
    run.advance(level.seconds.toDouble());
    expect(run.finished, isTrue);
    expect(run.arrivalOf(clinic)?.time, closeTo(forecast[clinic]!.time, .0001));
  });

  test('a full load leaves a stop pending until the next depot visit', () {
    final level = TrialCampaign.forVehicle(
      TrialCampaign.level(6),
      TrialVehicle.rentedScooter,
    );
    final [factory, clinic, bakery, market, florist] = level.parcels;
    final run = TrialRun(level, drawRoute: true);
    for (final stop in [
      'yard',
      factory.id,
      florist.id,
      market.id,
      bakery.id,
      'turn',
      'yard',
      trialDepot,
      clinic.id,
      'turn',
      bakery.id,
      'turn',
      'yard',
      trialDepot,
      'yard',
      'turn',
      bakery.id,
      market.id,
    ]) {
      expect(run.drawToPoint(level.points[stop]!), isTrue);
    }
    expect(run.drawingOrders, [factory, florist, clinic, bakery, market]);
    expect(run.canDispatch, isTrue);
    final forecast = run.plannedTrip.arrivals;
    run.dispatch();
    expect(run.cargo, [factory, florist]);
    run.advance(level.seconds.toDouble());
    expect(run.arrivalOf(florist)?.damaged, isTrue);
    expect(run.arrivalOf(market)?.time, closeTo(forecast[market]!.time, .0001));
  });

  test('one oversized parcel fills a two-slot trip until the line returns to the depot', () {
    final level = TrialCampaign.forDrawnRoute(TrialCampaign.level(8));
    final run = TrialRun(level, drawRoute: true);
    final bakery = level.parcels.first;
    expect(bakery.slots, 2);
    expect(run.drawingTripNumber, 1);
    expect(run.drawToPoint(level.points[bakery.id]!), isTrue);
    expect(run.drawingOrders, [bakery]);
    expect(run.drawingLoadedSlots, 2);
    expect(run.drawingNeedsReload, isTrue);
    expect(run.canDispatch, isFalse);
    expect(run.drawToPoint(level.points[trialDepot]!), isTrue);
    expect(run.drawingTripNumber, 2);
    expect(run.drawingLoadedSlots, 0);
    expect(run.drawingNeedsReload, isFalse);
    for (final id in ['florist', 'market']) {
      expect(run.drawToPoint(level.points[id]!), isTrue);
    }
    expect(run.drawingLoads.map((load) => load.map((parcel) => parcel.id)), [
      ['bakery'],
      ['florist', 'market'],
    ]);
    expect(run.canDispatch, isTrue);
  });

  test('both full-route levels can earn a medal with every vehicle', () {
    final routes = {
      3: [
        'market',
        trialDepot,
        'clinic',
        trialDepot,
        'westBank',
        'eastBank',
        'market',
        'bakery',
      ],
      6: [
        'yard',
        'factory',
        'yard',
        trialDepot,
        'yard',
        'turn',
        'bakery',
        'turn',
        'clinic',
        trialDepot,
        'yard',
        'turn',
        'florist',
        'market',
      ],
    };
    for (final MapEntry(key: number, value: route) in routes.entries) {
      for (final vehicle in TrialVehicle.values) {
        final level = TrialCampaign.forDrawnRoute(
          TrialCampaign.forVehicle(TrialCampaign.level(number), vehicle),
        );
        final run = TrialRun(level, drawRoute: true);
        final detail = 'level $number with ${vehicle.name}';
        for (final stop in route) {
          expect(
            run.drawToPoint(level.points[stop]!),
            isTrue,
            reason: '$detail toward $stop',
          );
        }
        expect(run.canDispatch, isTrue, reason: detail);
        run
          ..dispatch()
          ..advance(level.seconds.toDouble());
        expect(run.stars, 3, reason: detail);
        expect(
          run.now.ceil(),
          lessThanOrEqualTo(TrialCampaign.parSeconds(number)!),
          reason: detail,
        );
      }
    }
  });

  test(
    'every expanded manual level has a free three-star route for each vehicle',
    () {
      const paths = {
        4: [
          'clinic',
          trialDepot,
          'yard',
          'factory',
          'yard',
          trialDepot,
          'yard',
          'turn',
          'florist',
        ],
        7: ['market', trialDepot, 'pier'],
        8: ['bakery', trialDepot, 'florist', 'market'],
        9: ['yard', 'factory', 'yard', trialDepot, 'clinic', 'turn', 'florist'],
      };
      for (final number in [4, 5, 7, 8, 9, 10, 11]) {
        for (final vehicle in TrialVehicle.values) {
          final level = TrialCampaign.forDrawnRoute(
            TrialCampaign.forVehicle(TrialCampaign.level(number), vehicle),
          );
          final path =
              paths[number] ??
              switch ((number, vehicle.capacity)) {
                (5, 2) => const [
                  'pier',
                  'eastJunction',
                  'florist',
                  'eastJunction',
                  'eastBank',
                  'clinic',
                  trialDepot,
                  'market',
                  trialDepot,
                  'clinic',
                ],
                (5, _) => const [
                  'market',
                  trialDepot,
                  'pier',
                  'eastJunction',
                  'florist',
                  'eastJunction',
                  'eastBank',
                  'clinic',
                ],
                (10, 2) => const [
                  'bakery',
                  trialDepot,
                  'bakery',
                  'westSouth',
                  'midSouth',
                  'pier',
                  'market',
                  'pier',
                  'midSouth',
                  'westSouth',
                  'bakery',
                  trialDepot,
                  'bakery',
                  'westSouth',
                  'midSouth',
                  'eastSouth',
                  'clinic',
                ],
                (10, _) => const [
                  'bakery',
                  trialDepot,
                  'bakery',
                  'westSouth',
                  'midSouth',
                  'pier',
                  'market',
                  'clinic',
                ],
                (11, _) => const [
                  'yard',
                  'factory',
                  'yard',
                  trialDepot,
                  'clinic',
                  trialDepot,
                  'yard',
                  'bend',
                  'bakery',
                  'westCrest',
                  'clinic',
                  trialDepot,
                  'yard',
                  'bend',
                  'florist',
                  'market',
                ],
                _ => throw StateError('Missing route for level $number'),
              };
          final run = TrialRun(level, drawRoute: true);
          for (final node in path) {
            expect(
              run.drawToPoint(level.points[node]!),
              isTrue,
              reason: 'Level $number, $node',
            );
          }
          expect(run.drawnPassCost, 0);
          expect(
            run.canDispatch,
            isTrue,
            reason: 'Level $number, ${vehicle.name}',
          );
          final forecast = run.plannedTrip.arrivals;
          run
            ..dispatch()
            ..advance(level.seconds.toDouble());
          expect(run.stars, 3, reason: 'Level $number, ${vehicle.name}');
          for (final parcel in level.parcels) {
            expect(
              run.arrivalOf(parcel)!.time,
              closeTo(forecast[parcel]!.time, .0001),
            );
          }
        }
      }
    },
  );

  test('a drawn express load waits for release and resumes during the same dispatch', () {
    final level = TrialCampaign.forDrawnRoute(TrialCampaign.level(8));
    final run = TrialRun(level, drawRoute: true);
    for (final node in ['florist', 'market', 'florist', trialDepot, 'bakery']) {
      expect(run.drawToPoint(level.points[node]!), isTrue);
    }
    run.dispatch();
    expect(run.waitingForPickup, 8);
    expect(run.active, isNull);
    run.advance(9);
    expect(run.waitingForPickup, isNull);
    expect(run.active, isNotNull);
    expect(run.edgeProgress, greaterThan(0));
  });

  test(
    'the canal fee is a single pass and automatic routing uses the free road',
    () {
      final level = TrialCampaign.forDrawnRoute(TrialCampaign.level(10));
      final pass = level.passes.single;
      expect(
        level.path(trialDepot, 'pier', 0, safe: false).any(pass.matches),
        isFalse,
      );
      final run = TrialRun(level, drawRoute: true);
      for (final node in [
        'westNorth',
        'pier',
        'westNorth',
        trialDepot,
        'westNorth',
        'pier',
      ]) {
        expect(run.drawToPoint(level.points[node]!), isTrue);
      }
      expect(run.drawnPassCost, pass.coins);
    },
  );

  test('the courier follows off-center bends and the entire drawn tail', () {
    final level = TrialCampaign.forVehicle(
      TrialCampaign.level(3),
      TrialVehicle.rentedScooter,
    );
    final run = TrialRun(level, drawRoute: true);
    const bend = (x: -1.0, y: .5);
    const offRoad = (x: 1.0, y: 2.0);
    expect(run.drawToPoint(bend), isTrue);
    expect(run.drawToPoint(offRoad), isFalse);
    final clipped = run.drawingEnd;
    expect(clipped.y, greaterThan(bend.y));
    expect(clipped.y, lessThanOrEqualTo(.83));
    run.toggleRouting();
    expect(run.drawing, isFalse);
    run.choose(level.parcels.first);
    expect(run.canDispatch, isTrue);
    run.toggleRouting();
    expect(run.drawingEnd, clipped);
    expect(run.canDispatch, isFalse);
    for (final id in [
      'market',
      trialDepot,
      'clinic',
      trialDepot,
      'westBank',
      'eastBank',
      'market',
      'bakery',
    ]) {
      expect(run.drawToPoint(level.points[id]!), isTrue);
    }
    expect(run.canDispatch, isTrue);
    const finish = (x: 8.4, y: -2.5);
    expect(run.drawToPoint(finish), isTrue);
    run.dispatch();
    final edge = run.active! as TrialStrokeEdge;
    final bendIndex = edge.points.indexOf(bend);
    expect(bendIndex, greaterThan(0));
    run.advance(level.vehicle.secondsOn(edge) * edge.fractionAt(bendIndex));
    final location = edge.pointAt(run.edgeProgress);
    expect(location.x, closeTo(bend.x, .0001));
    expect(location.y, closeTo(bend.y, .0001));
    final last = level.parcels[1];
    while (run.arrivalOf(last) == null && !run.finished) {
      run.advance(.01);
    }
    expect(run.arrivalOf(last), isNotNull);
    expect(run.finished, isFalse);
    run.advance(10);
    expect(run.finished, isTrue);
    expect(run.strokeParked, finish);
  });

  test('automatic routing resumes at a road reopening within a long frame', () {
    final level = TrialCampaign.level(3).copyWith(
      closures: [
        const TrialGate(trialDepot, 'market', 0, 10),
        const TrialGate(trialDepot, 'westBank', 0, 10),
      ],
    );
    final run = TrialRun(level);
    dispatch(run, [0]);
    expect(run.roadOpensAt, 10);
    run.advance(13);
    expect(run.node, 'westBank');
    expect(run.active?.to, 'eastBank');
    expect(run.edgeProgress, greaterThan(0));
    expect(run.now, 13);
  });

  test('a drawn route advances through a receiving window and finishes', () {
    final level = TrialCampaign.forVehicle(
      TrialCampaign.level(3),
      TrialVehicle.rentedScooter,
    );
    final [market, bakery, clinic] = level.parcels;
    final run = TrialRun(level, drawRoute: true);
    for (final stop in [
      clinic.id,
      trialDepot,
      'westBank',
      'eastBank',
      market.id,
      bakery.id,
    ]) {
      expect(run.drawToPoint(level.points[stop]!), isTrue);
    }
    run
      ..dispatch()
      ..advance(4);
    expect(run.waitingFor, clinic);
    expect(run.active, isNull);
    run.advance(5);
    expect(run.arrivalOf(clinic)?.time, clinic.opensAt);
    expect(run.active, isA<TrialStrokeEdge>());
    run.advance(level.seconds.toDouble());
    expect(run.finished, isTrue);
    expect(run.arrivalOf(bakery), isNotNull);
  });

  test('the rough fork asks for a route and both choices carry a cost', () {
    final level = DeliveryTrial.levels[3];
    final florist = level.parcels.first;
    final factory = level.parcels[1];
    for (final route in TrialRoute.values) {
      final run = TrialRun(level);
      dispatch(run, [1, 0]);
      run.advance(3);
      expect(run.node, 'yard');
      expect(run.active, isNull);
      expect(run.fork!.secondsFor(TrialRoute.shortcut), 7);
      expect(run.fork!.secondsFor(TrialRoute.detour), 12);
      run.advance(4.5);
      expect(run.active, isNull);
      run.selectRoute(route);
      expect(run.fork, isNull);
      expect(run.roughEvent, route == TrialRoute.shortcut ? 1 : 0);
      expect(run.roughDamage, route == TrialRoute.shortcut);
      run.advance(26);
      final shortcut = route == TrialRoute.shortcut;
      expect(run.arrivalOf(florist)!.damaged, shortcut);
      expect(run.arrivalOf(factory)!.onTime(factory), shortcut);
      expect(run.onTime, 1);
    }
  });

  test('arrival feedback follows the actual deadline and condition', () {
    const parcel = TrialParcel(TrialPlace.bakery, 20);
    expect(
      const TrialArrival(15, damaged: false).outcomeFor(parcel),
      TrialOutcome.early,
    );
    expect(
      const TrialArrival(20, damaged: false).outcomeFor(parcel),
      TrialOutcome.onTime,
    );
    expect(
      const TrialArrival(21, damaged: false).outcomeFor(parcel),
      TrialOutcome.late,
    );
    expect(
      const TrialArrival(15, damaged: true).outcomeFor(parcel),
      TrialOutcome.damaged,
    );
  });

  test('rush hour punishes grouping the fragile order with the urgent factory stop', () {
    final run = TrialRun(DeliveryTrial.levels[5]);
    dispatch(run, [0, 4]);
    run.advance(3);
    expect(run.fork, isNotNull);
    run
      ..selectRoute(TrialRoute.detour)
      ..advance(25);
    final factory = run.level.parcels.first;
    expect(run.arrivalOf(factory)!.onTime(factory), isFalse);
  });

  test('the receiving window rewards market first and explains the wait', () {
    final level = DeliveryTrial.levels[6];
    final [pier, market] = level.parcels;
    final deadlineFirst = TrialRun(level);
    dispatch(deadlineFirst, [0, 1]);
    deadlineFirst.advance(7);
    expect(deadlineFirst.waitingFor, pier);
    expect(deadlineFirst.arrivalOf(pier), isNull);
    deadlineFirst.advance(25);
    expect(deadlineFirst.arrivalOf(pier)!.time, 15);
    expect(deadlineFirst.arrivalOf(pier)!.waited, 9);
    expect(deadlineFirst.arrivalOf(market)!.time, closeTo(25, .001));
    expect(deadlineFirst.stars, 0);

    final marketFirst = TrialRun(level)
      ..choose(market)
      ..choose(pier);
    expect(marketFirst.plannedTrip.arrivals[market]?.time, 4);
    expect(marketFirst.plannedTrip.arrivals[pier]?.time, 15);
    marketFirst
      ..dispatch()
      ..advance(32);
    expect(marketFirst.arrivalOf(pier)!.waited, 1);
    expect(marketFirst.stars, 3);
  });

  test('a courier can leave a closed receiver and come back', () {
    final level = DeliveryTrial.levels[6];
    final run = TrialRun(level);
    dispatch(run, [0, 1]);
    run
      ..advance(7)
      ..choose(level.parcels[1])
      ..advance(30);
    expect(run.waitingFor, isNull);
    expect(run.arrivalOf(level.parcels[0])!.waited, 0);
    expect(run.arrivalOf(level.parcels[1])!.onTime(level.parcels[1]), isTrue);
    expect(run.stars, 0);
  });

  test('level 2 rewards planning around the Market window and bulky load', () {
    final level = DeliveryTrial.levels[1];
    final [bakery, market, florist] = level.parcels;
    final sorted = TrialRun(level);
    dispatch(sorted, [1, 0]);
    sorted.advance(28);
    dispatch(sorted, [2]);
    sorted.advance(17);
    expect(sorted.arrivalOf(bakery)!.onTime(bakery), isFalse);
    expect(sorted.stars, lessThan(3));

    final planned = TrialRun(level)..choose(florist);
    expect(planned.loadedSlots, 2);
    expect(planned.canChoose(bakery), isFalse);
    planned.choose(florist);
    dispatch(planned, [0, 1]);
    planned.advance(26);
    dispatch(planned, [2]);
    planned.advance(19);
    expect(planned.arrivalOf(market)!.onTime(market), isTrue);
    expect(planned.stars, 3);

    final van = TrialRun(level.copyWith(vehicle: TrialVehicle.van))
      ..choose(florist)
      ..choose(bakery);
    expect(van.loadedSlots, 3);
    expect(van.canChoose(market), isFalse);
  });

  test(
    'the depot forecast warns about a late stop and follows reordered cargo',
    () {
      final level = DeliveryTrial.levels[1];
      final [bakery, market, _] = level.parcels;
      final run = TrialRun(level)
        ..choose(market)
        ..choose(bakery);
      expect(run.plannedTrip.arrivals[market]?.time, 12);
      expect(run.plannedTrip.arrivals[bakery]?.onTime(bakery), isFalse);
      expect(run.trail.last.to, bakery.id);
      run.moveEarlier(bakery);
      final plan = run.plannedTrip;
      expect(run.cargo, [bakery, market]);
      expect(run.trail.last.to, market.id);
      expect(run.loadedSlots, 2);
      expect(run.started, isFalse);
      expect(run.now, 0);
      expect(plan.arrivals.values, hasLength(2));
      expect(plan.arrivals[bakery]?.onTime(bakery), isTrue);
      expect(plan.arrivals[market]?.onTime(market), isTrue);

      run
        ..dispatch()
        ..advance(18);
      expect(run.arrivalOf(bakery)?.time, plan.arrivals[bakery]?.time);
      expect(run.arrivalOf(market)?.time, plan.arrivals[market]?.time);
    },
  );

  test('the express parcel loads only at the depot after release', () {
    final level = DeliveryTrial.levels[7];
    final express = level.parcels[1];
    final run = TrialRun(level);
    expect(run.canChoose(express), isFalse);
    dispatch(run, [0]);
    run
      ..advance(4)
      ..choose(express);
    expect(run.queuedPickup, express);
    expect(run.cargo, isNot(contains(express)));
    run.advance(9.6);
    expect(run.atDepot, isTrue);
    expect(run.queuedPickup, isNull);
    expect(run.cargo, [express]);
    dispatch(run, [2]);
    run.advance(24);
    expect(run.stars, 3);

    final withoutPickup = TrialRun(level);
    dispatch(withoutPickup, [0, 2]);
    withoutPickup.advance(22);
    dispatch(withoutPickup, [1]);
    withoutPickup.advance(16);
    expect(withoutPickup.arrivalOf(express)!.onTime(express), isFalse);
    expect(withoutPickup.stars, 0);
  });

  test('pairing the urgent parcel with the clinic keeps the flowers safe', () {
    final level = DeliveryTrial.levels[8];
    final [factory, flowers, clinic] = level.parcels;
    for (final choice in TrialRoute.values) {
      final deadlineFirst = TrialRun(level);
      dispatch(deadlineFirst, [0, 1]);
      deadlineFirst
        ..advance(3)
        ..selectRoute(choice)
        ..advance(26);
      dispatch(deadlineFirst, [2]);
      deadlineFirst.advance(24);
      expect(
        deadlineFirst.arrivalOf(factory)!.onTime(factory),
        choice == TrialRoute.shortcut,
      );
      expect(
        deadlineFirst.arrivalOf(flowers)!.damaged,
        choice == TrialRoute.shortcut,
      );
      expect(deadlineFirst.stars, 0);
    }

    final split = TrialRun(level);
    dispatch(split, [0, 2]);
    split.advance(28);
    expect(split.arrivalOf(clinic)!.onTime(clinic), isTrue);
    dispatch(split, [1]);
    split.advance(30);
    expect(split.stars, 3);
  });

  test(
    'reordering changes the destination at a junction and pause freezes time',
    () {
      final run = TrialRun(DeliveryTrial.levels[1])..advance(30);
      expect(run.now, 0);
      dispatch(run, [0, 1, 2]);
      expect(run.cargo, hasLength(2));
      run.advance(2);
      final street = run.active;
      run.choose(run.level.parcels[1]);
      expect(run.active, same(street));
      run
        ..paused = true
        ..advance(30);
      expect(run.now, 2);
      run
        ..paused = false
        ..advance(3);
      expect(run.active!.to, 'market');
    },
  );
}
