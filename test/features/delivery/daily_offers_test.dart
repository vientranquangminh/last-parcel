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
      expect(a.graph.edges, b.graph.edges);
      final district = District.current(day, day * 2);
      final open = district.openRoads(graph);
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
          return plan.canDispatch && plan.onTimeCount == 1 && plan.profit > 0;
        }),
        isTrue,
      );
      if (day < 4) expect(a.graph.edges, open.edges);
      expect(
        a.graph.edges.every(
          (edge) => edge.isClosed || district.includesRoad(a.graph, edge),
        ),
        isTrue,
      );
      types.addAll(a.orders.map((order) => order.type));
      closed |= a.graph.edges.any(
        (edge) => edge.isClosed && district.includesRoad(a.graph, edge),
      );
      rough |= a.graph.edges.any((edge) => edge.isRough);
      slow |= a.graph.edges.any((edge) => edge.trafficMultiplier > 1);
    }
    expect(types, containsAll(OrderType.values));
    expect(closed && rough && slow, isTrue);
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
  test('retry limit falls back to feasible standard orders', () {
    final fallback = generateDay(graph, 7, attempts: 0);
    expect(fallback.orders.length, 4);
    expect(fallback.graph.edges, District.residential.openRoads(graph).edges);
  });

  test('rush jobs can arrive on time in the opposite deadline order', () {
    var found = false;
    for (var seed = 0; seed < 20; seed++) {
      final daily = generateDay(graph, 2, seed: seed);
      final rush =
          daily.orders.where((order) => order.type == OrderType.express).toList()
            ..sort((a, b) => a.deadlineMinutes.compareTo(b.deadlineMinutes));
      if (rush.length != 2) continue;
      DeliveryPlan plan(Iterable<DeliveryOrder> orders) => planDelivery(
        graph: daily.graph,
        vehicle: prototypeBicycle,
        orders: orders.toList(),
        shiftMinutes: prototypeShiftMinutes,
      );
      final deadlineFirst = plan(rush);
      final reverse = plan(rush.reversed);
      if (deadlineFirst.canDispatch &&
          reverse.canDispatch &&
          reverse.onTimeCount == 2 &&
          reverse.profit > deadlineFirst.profit) {
        found = true;
        break;
      }
    }
    expect(found, isTrue);
  });

  test('the planner uses unlocked roads and newly opened districts connect', () {
    final residential = generateDay(graph, 1);
    expect(
      residential.graph.shortestPath(
        'depot',
        'west',
        vehicleSpeedKph: 15,
        vehicleTag: 'bicycle',
      ),
      isNull,
    );
    final commercial = generateDay(graph, 6, onTime: 8, attempts: 0);
    expect(
      commercial.graph.shortestPath(
        'depot',
        'west',
        vehicleSpeedKph: 15,
        vehicleTag: 'bicycle',
      ),
      isNotNull,
    );
  });
}
