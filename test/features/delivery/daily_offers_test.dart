import 'dart:convert';
import 'dart:io';

import 'package:flutter_template/features/delivery/data/model/daily_offers.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/prototype_day.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final graph = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  test('1000 days repeat exactly and have a profitable bicycle trip', () {
    final types = <OrderType>{};
    var closed = false, rough = false, slow = false;
    for (var day = 2; day <= 1001; day++) {
      final a = generateDay(graph, day, onTime: day * 2, capacity: 5);
      final b = generateDay(graph, day, onTime: day * 2, capacity: 5);
      expect(a.orders, b.orders);
      expect(a.pair, b.pair);
      expect(a.graph.edges, b.graph.edges);
      expect(
        a.orders.map((o) => o.destinationNodeId).toSet().length,
        a.orders.length,
      );
      expect(a.orders.length, inInclusiveRange(4, 8));
      expect(
        a.orders.any((order) {
          final plan = planDelivery(
            graph: a.graph,
            vehicle: prototypeBicycle,
            orders: [order],
            shiftMinutes: 180,
          );
          return plan.canDispatch && plan.profit > 0;
        }),
        isTrue,
      );
      if (day < 4) expect(a.graph.edges, graph.edges);
      types.addAll(a.orders.map((order) => order.type));
      closed |= a.graph.edges.any((edge) => edge.isClosed);
      rough |= a.graph.edges.any((edge) => edge.isRough);
      slow |= a.graph.edges.any((edge) => edge.trafficMultiplier > 1);
    }
    expect(types, containsAll(OrderType.values));
    expect(closed && rough && slow, isTrue);
  });

  test('the pair bonus is feasible and can favor the later deadline first', () {
    var reverseDeadlineDays = 0;
    for (var day = 2; day <= 60; day++) {
      final daily = generateDay(graph, day, capacity: 5, onTime: day * 2);
      final pair = daily.pair;
      if (pair == null) continue;
      final first = daily.orders.singleWhere(
        (order) => order.id == pair.firstId,
      );
      final second = daily.orders.singleWhere(
        (order) => order.id == pair.secondId,
      );
      DeliveryPlan preview(List<DeliveryOrder> orders) => planDelivery(
        graph: daily.graph,
        vehicle: prototypeBicycle,
        orders: orders,
        shiftMinutes: prototypeShiftMinutes,
        pair: pair,
      );

      final forward = preview([first, second]);
      final reverse = preview([second, first]);
      expect([forward.pairReward, reverse.pairReward], contains(pair.reward));
      expect(preview([first]).pairReward, 0);
      expect(preview([second]).pairReward, 0);
      if (first.deadlineMinutes < second.deadlineMinutes &&
          forward.pairReward == 0 &&
          reverse.pairReward == pair.reward) {
        reverseDeadlineDays++;
        expect(
          reverse.revenue,
          reverse.stops.fold(0, (sum, stop) => sum + stop.earned) + pair.reward,
        );
        expect(reverse.lateCount, 0);
      }
    }
    expect(reverseDeadlineDays, greaterThan(0));
  });
  test('districts require both milestones and endless days stay bounded', () {
    expect(District.current(5, 8), District.residential);
    expect(District.current(6, 7), District.residential);
    expect(District.current(6, 8), District.commercial);
    expect(District.current(16, 29), District.commercial);
    expect(District.current(16, 30), District.industrial);
    expect(generateDay(graph, 31, onTime: 30).orders.length, 8);
    expect(generateDay(graph, 100, onTime: 0).orders.length, 4);
  });

  test('an unlocked city rotates the district of its featured offer', () {
    expect(
      [
        for (var day = 24; day <= 26; day++)
          generateDay(graph, day, onTime: 48, capacity: 5).featuredDistrict,
      ],
      [District.commercial, District.industrial, District.residential],
    );
  });

  test('retry limit falls back to feasible standard orders', () {
    final fallback = generateDay(graph, 7, attempts: 0);
    expect(fallback.orders.length, 4);
    expect(fallback.graph, graph);
  });
}
