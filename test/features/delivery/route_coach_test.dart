import 'dart:convert';
import 'dart:io';

import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/prototype_day.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/model/route_coach.dart';
import 'package:flutter_template/features/delivery/data/model/shift_challenge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );

  test('the benchmark finds the most profitable and most stamped routes', () {
    final challenge = ShiftChallenge.forOffers(base, prototypeOffers);
    final benchmark = benchmarkRoutes(
      graph: base,
      vehicle: prototypeBicycle,
      offers: prototypeOffers,
      shiftMinutes: prototypeShiftMinutes,
      challenge: challenge,
    )!;
    expect(benchmark.mostProfit.stops.map((stop) => stop.order.id), [
      'bakery',
      'market',
    ]);
    expect(benchmark.mostProfit.profit, 91);

    var bestStamps = 0;
    var bestProfit = 0;
    for (final first in prototypeOffers) {
      for (final second in [null, ...prototypeOffers]) {
        if (second == first) continue;
        final plan = planDelivery(
          graph: base,
          vehicle: prototypeBicycle,
          orders: [first, ?second],
          shiftMinutes: prototypeShiftMinutes,
        );
        if (!plan.canDispatch) continue;
        expect(plan.profit, lessThanOrEqualTo(benchmark.mostProfit.profit));
        bestStamps = bestStamps > challenge.earnedBy(plan).length
            ? bestStamps
            : challenge.earnedBy(plan).length;
        bestProfit = plan.profit > bestProfit ? plan.profit : bestProfit;
      }
    }
    expect(benchmark.starsOf(challenge), hasLength(bestStamps));
    expect(benchmark.mostProfit.profit, bestProfit);
  });

  test('no feasible route gives no benchmark', () {
    expect(
      benchmarkRoutes(
        graph: base,
        vehicle: prototypeBicycle,
        offers: const [],
        shiftMinutes: prototypeShiftMinutes,
      ),
      isNull,
    );
  });

  test('a replay targets the sprint after keeping the other two stamps', () {
    final challenge = ShiftChallenge.forOffers(base, prototypeOffers, day: 24);
    final benchmark = benchmarkRoutes(
      graph: base,
      vehicle: prototypeBicycle,
      offers: prototypeOffers,
      shiftMinutes: prototypeShiftMinutes,
      challenge: challenge,
    )!;
    const kept = {ShiftStamp.cleared, ShiftStamp.cargo};

    expect(challenge.earnedBy(benchmark.mostProfit), kept);
    final retry = benchmark.forMissingStamps(kept)!;
    expect(retry.stops, hasLength(1));
    expect(challenge.earnedBy(retry).difference(kept), {ShiftStamp.sprint});
    expect(benchmark.forMissingStamps({...kept, ShiftStamp.sprint}), isNull);
  });
}
