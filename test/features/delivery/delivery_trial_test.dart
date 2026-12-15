import 'package:flutter_template/features/delivery/data/model/delivery_trial.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void dispatch(TrialRun run, Iterable<int> indexes) {
    for (final index in indexes) {
      run.choose(run.level.parcels[index]);
    }
    run.dispatch();
  }

  test(
    'all six maps use horizontal or vertical roads and landlocked stops',
    () {
      expect(DeliveryTrial.levels, hasLength(6));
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

  test('each level has a gold route with four seconds to reload', () {
    const plans = [
      [
        [0],
      ],
      [
        [0, 1],
        [2],
      ],
      [
        [0, 1],
        [2],
      ],
      [
        [1, 2],
        [0],
      ],
      [
        [0, 1],
        [2, 3],
      ],
      [
        [0, 1],
        [2, 3],
        [4],
      ],
    ];
    for (final (index, plan) in plans.indexed) {
      final run = TrialRun(DeliveryTrial.levels[index]);
      for (final (trip, orders) in plan.indexed) {
        if (trip > 0) {
          run.advance(4);
          expect(
            run.atDepot,
            isTrue,
            reason: 'level ${index + 1} return $trip',
          );
        }
        dispatch(run, orders);
        while (!run.atDepot && !run.finished) {
          if (run.fork != null) {
            run.selectRoute(TrialRoute.detour);
          }
          run.advance(.25);
        }
      }
      expect(run.stars, 3, reason: 'level ${index + 1} gold route');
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
      expect(nearFirst.stars, 2);
    },
  );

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
      run.advance(2);
      expect(run.active, isNull);
      run.selectRoute(route);
      expect(run.fork, isNull);
      expect(run.roughEvent, route == TrialRoute.shortcut ? 1 : 0);
      expect(run.roughDamage, route == TrialRoute.shortcut);
      run.advance(20);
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
    final run = TrialRun(DeliveryTrial.levels.last);
    dispatch(run, [0, 4]);
    run.advance(3);
    expect(run.fork, isNotNull);
    run
      ..selectRoute(TrialRoute.detour)
      ..advance(25);
    final factory = run.level.parcels.first;
    expect(run.arrivalOf(factory)!.onTime(factory), isFalse);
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
