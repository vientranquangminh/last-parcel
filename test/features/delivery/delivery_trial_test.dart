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
    'all five maps use horizontal or vertical roads and landlocked stops',
    () {
      expect(DeliveryTrial.levels, hasLength(5));
      for (final level in DeliveryTrial.levels) {
        expect(
          level.points.keys.every((id) => level.districtOf(id) >= 0),
          isTrue,
        );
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

  test('each level awards three stars on a specific repeatable plan', () {
    const plans = [
      (first: [0], returnAt: 0, second: <int>[]),
      (first: [0, 1], returnAt: 41, second: [2]),
      (first: [0, 1], returnAt: 44, second: [2]),
      (first: [0, 1], returnAt: 38, second: [2]),
      (first: [0, 1], returnAt: 49, second: [2, 3]),
    ];
    for (final (index, plan) in plans.indexed) {
      final run = TrialRun(DeliveryTrial.levels[index]);
      dispatch(run, plan.first);
      if (plan.second.isNotEmpty) {
        run.advance(plan.returnAt.toDouble());
        expect(run.atDepot, isTrue, reason: 'level ${index + 1} return');
        dispatch(run, plan.second);
      }
      run.advance(run.level.seconds.toDouble());
      expect(run.stars, 3, reason: 'level ${index + 1} gold plan');
    }
  });

  test(
    'the drawbridge rewards crossing first with the same orders and clock',
    () {
      final level = DeliveryTrial.levels[2];
      final nearFirst = TrialRun(level);
      dispatch(nearFirst, [2]);
      nearFirst.advance(16);
      expect(nearFirst.atDepot, isTrue);
      expect(level.gate!.blocks(nearFirst.now), isTrue);
      dispatch(nearFirst, [0, 1]);
      expect(nearFirst.active!.to, 'westBank');
      nearFirst.advance(60);
      expect(nearFirst.arrivalOf(level.parcels.first)!.time, 38);
      expect(nearFirst.arrivalOf(level.parcels[1])!.time, 44);
      expect(nearFirst.stars, 2);
    },
  );

  test('entering a rough road with fragile freight can cost a star', () {
    final run = TrialRun(DeliveryTrial.levels[3])..avoidRough = false;
    dispatch(run, [0, 1]);
    run.advance(60);
    expect(run.arrivalOf(run.level.parcels.first)!.damaged, isTrue);
    expect(run.onTime, 1);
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
        ..advance(6);
      expect(run.active!.to, 'market');
    },
  );
}
