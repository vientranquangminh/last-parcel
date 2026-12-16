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

  test('a drawn bridge route keeps the chosen roads and predicts waiting', () {
    final level = TrialCampaign.forVehicle(
      TrialCampaign.level(3),
      TrialVehicle.rentedScooter,
    );
    final [market, bakery, clinic] = level.parcels;
    final run = TrialRun(level)
      ..setDrawing(true)
      ..choose(market)
      ..choose(clinic);

    expect(run.drawTo('eastBank'), isFalse);
    expect(run.canDispatch, isFalse);
    expect(run.drawTo(market.id), isTrue);
    expect(run.drawTo(bakery.id), isTrue);
    run.undoDrawing();
    expect(run.drawingEnd, market.id);
    for (final stop in [trialDepot, clinic.id]) {
      expect(run.drawTo(stop), isTrue);
    }
    final direct = run.plannedTrip;
    expect(direct.arrivals[clinic]?.onTime(clinic), isTrue);
    expect(run.trail.map((road) => road.to), [
      market.id,
      trialDepot,
      clinic.id,
    ]);

    run.undoDrawing(all: true);
    for (final stop in [
      'westBank',
      'eastBank',
      market.id,
      trialDepot,
      clinic.id,
    ]) {
      expect(run.drawTo(stop), isTrue);
    }
    expect(run.plannedTrip.roadWaitSeconds, 20);
    final late = run.plannedTrip.arrivals[clinic]!;
    expect(late.onTime(clinic), isFalse);
    run.dispatch();
    expect(run.active?.to, 'westBank');
    run.advance(14);
    expect(run.node, market.id);
    expect(run.active, isNull);
    expect(run.roadOpensAt, 31);
    expect(run.trail.first.to, trialDepot);
    run.advance(40);
    expect(run.atDepot, isTrue);
    expect(run.arrivalOf(clinic)!.time, closeTo(late.time, .0001));
    final parkedAt = run.now;
    run.advance(4);
    expect(run.now, parkedAt);
  });

  test('connect extends the draft to each stop and respects the bridge', () {
    final level = TrialCampaign.forVehicle(
      TrialCampaign.level(3),
      TrialVehicle.rentedScooter,
    );
    final [market, _, clinic] = level.parcels;
    final run = TrialRun(level)
      ..setDrawing(true)
      ..choose(market)
      ..choose(clinic);
    expect(run.drawTo('westBank'), isTrue);
    expect(run.drawTo('eastBank'), isTrue);
    expect(run.connectDrawing(), isTrue);
    expect(run.trail.map((road) => road.to), [
      'westBank',
      'eastBank',
      market.id,
    ]);
    expect(run.nextDrawingStop, clinic);
    expect(run.connectDrawing(), isTrue);
    expect(run.trail.map((road) => road.to), [
      'westBank',
      'eastBank',
      market.id,
      'eastBank',
      'westBank',
      trialDepot,
      clinic.id,
    ]);
    expect(run.plannedTrip.roadWaitSeconds, 0);
    expect(run.canDispatch, isTrue);
    expect(run.connectDrawing(), isFalse);
  });

  test('the planner stops the clock at the depot in auto mode too', () {
    final level = TrialCampaign.level(3);
    final run = TrialRun(level, pauseAtDepot: true);
    expect(run.planningClockStopped, isTrue);
    dispatch(run, [2]);
    expect(run.planningClockStopped, isFalse);
    run.advance(20);
    expect(run.planningClockStopped, isTrue);
    final parkedAt = run.now;
    expect(parkedAt, lessThan(20));
    run.advance(4);
    expect(run.now, parkedAt);
    dispatch(run, [0]);
    run.advance(1);
    expect(run.now, parkedAt + 1);
  });

  test('the same loaded orders clear level 6 only on the paved drawing', () {
    final level = TrialCampaign.forVehicle(
      TrialCampaign.level(6),
      TrialVehicle.rentedScooter,
    );
    final [factory, clinic, bakery, market, florist] = level.parcels;
    for (final rough in [false, true]) {
      final run = TrialRun(level)..setDrawing(true);
      void trip(List<TrialParcel> parcels, List<String> stops) {
        for (final parcel in parcels) {
          run.choose(parcel);
        }
        for (final stop in stops) {
          expect(run.drawTo(stop), isTrue);
        }
        expect(run.canDispatch, isTrue);
        run
          ..dispatch()
          ..advance(level.seconds.toDouble());
      }

      trip(
        [factory, clinic],
        ['yard', factory.id, 'yard', trialDepot, clinic.id],
      );
      for (final parcel in [bakery, florist]) {
        run.choose(parcel);
      }
      for (final stop in [
        'yard',
        'turn',
        bakery.id,
        if (rough) ...['turn', 'yard', factory.id] else market.id,
        florist.id,
      ]) {
        expect(run.drawTo(stop), isTrue);
      }
      final forecast = run.plannedTrip.arrivals[florist]!;
      expect(forecast.damaged, rough);
      run
        ..dispatch()
        ..advance(level.seconds.toDouble());
      expect(run.arrivalOf(florist)?.damaged, rough);
      expect(run.arrivalOf(florist)!.time, closeTo(forecast.time, .0001));
      trip([market], ['yard', 'turn', bakery.id, market.id]);
      expect(run.stars, rough ? 0 : 3);
    }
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
