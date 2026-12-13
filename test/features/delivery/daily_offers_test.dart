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
      final a = generateDay(graph, day, capacity: 5);
      final b = generateDay(graph, day, capacity: 5);
      expect(a.orders, b.orders);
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
  test('retry limit falls back to feasible standard orders', () {
    final fallback = generateDay(graph, 7, attempts: 0);
    expect(fallback.orders.length, 4);
    expect(fallback.graph, graph);
  });
}
