import 'dart:convert';
import 'dart:io';

import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/prototype_day.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const depot = RoadNode('depot', .1, .1, 'test', RoadNodeKind.depot);
  const stop = RoadNode('stop', .8, .8, 'test', RoadNodeKind.delivery);
  const junction = RoadNode('junction', .5, .5, 'test', RoadNodeKind.junction);
  final fixture = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ) as Map<String, dynamic>,
  );

  RoadEdge edge(
    String from,
    String to,
    double meters, {
    double speed = 30,
    bool closed = false,
    bool rough = false,
    Set<String> tags = const {},
    double traffic = 1,
  }) => RoadEdge(
    id: '$from-$to',
    from: from,
    to: to,
    distanceMeters: meters,
    baseSpeedKph: speed,
    isClosed: closed,
    isRough: rough,
    allowedVehicleTags: tags,
    trafficMultiplier: traffic,
  );

  List<RoadEdge>? path(
    RoadGraph graph,
    String from,
    String to, {
    bool avoidRough = false,
  }) => graph.shortestPath(
    from,
    to,
    vehicleSpeedKph: 15,
    vehicleTag: 'bicycle',
    avoidRough: avoidRough,
  );

  DeliveryPlan plan(
    RoadGraph graph,
    List<DeliveryOrder> orders, {
    double shift = 180,
  }) => planDelivery(
    graph: graph,
    vehicle: prototypeBicycle,
    orders: orders,
    shiftMinutes: shift,
  );

  test('fixture has bidirectional depot access and express order rewards prioritization', () {
    expect(
      fixture.canServeDistrict(
        'residential',
        vehicleSpeedKph: 15,
        vehicleTag: 'bicycle',
      ),
      isTrue,
    );
    final standardFirst = plan(fixture, prototypeOffers.take(2).toList());
    final expressFirst = plan(
      fixture,
      prototypeOffers.take(2).toList().reversed.toList(),
    );

    expect(standardFirst.canDispatch, isTrue);
    expect(expressFirst.canDispatch, isTrue);
    expect(standardFirst.lateCount, 1);
    expect(expressFirst.lateCount, 0);
    expect(expressFirst.profit, greaterThan(standardFirst.profit));
    expect(expressFirst.segments.last.edge.to, fixture.depot.id);
    expect(plan(fixture, prototypeOffers).issue, PlanIssue.overCapacity);
    expect(plan(fixture, []).issue, PlanIssue.empty);
  });

  test('minimizes time instead of distance and respects directed edges', () {
    final graph = RoadGraph(
      [depot, junction, stop],
      [
        edge('depot', 'stop', 1000, speed: 5, traffic: 2),
        edge('depot', 'junction', 700),
        edge('junction', 'stop', 700),
      ],
    );
    expect(path(graph, 'depot', 'stop')!.map((edge) => edge.to), [
      'junction',
      'stop',
    ]);
    expect(path(graph, 'stop', 'depot'), isNull);
    expect(
      graph.canServeDistrict(
        'test',
        vehicleSpeedKph: 15,
        vehicleTag: 'bicycle',
      ),
      isFalse,
    );
  });

  test('equal-time paths choose the lexicographically earlier node', () {
    const alternative = RoadNode(
      'alternative',
      .4,
      .4,
      'test',
      RoadNodeKind.junction,
    );
    final graph = RoadGraph(
      [depot, junction, alternative, stop],
      [
        edge('depot', 'junction', 500),
        edge('junction', 'stop', 500),
        edge('depot', 'alternative', 500),
        edge('alternative', 'stop', 500),
      ],
    );
    expect(path(graph, 'depot', 'stop')!.first.to, 'alternative');
  });

  test('closed, vehicle-restricted and rough roads are filtered', () {
    for (final unavailable in [
      edge('depot', 'stop', 100, closed: true),
      edge('depot', 'stop', 100, tags: {'van'}),
      edge('depot', 'stop', 100, rough: true),
    ]) {
      final graph = RoadGraph(
        [depot, junction, stop],
        [
          unavailable,
          edge('depot', 'junction', 500),
          edge('junction', 'stop', 500),
        ],
      );
      expect(
        path(graph, 'depot', 'stop', avoidRough: true)!.first.to,
        'junction',
      );
    }
  });

  test(
    'includes service time and return leg at the deadline and shift boundaries',
    () {
      const order = DeliveryOrder(
        id: 'order',
        destinationNodeId: 'stop',
        type: OrderType.standard,
        size: 1,
        reward: 25,
        deadlineMinutes: 6,
      );
      final outgoing = edge('depot', 'stop', 1000);
      final returning = edge('stop', 'depot', 1000);
      final graph = RoadGraph([depot, stop], [outgoing, returning]);
      final exact = plan(graph, [order], shift: 10);

      expect(exact.onTimeCount, 1);
      expect(exact.returnMinutes, 10);
      expect(exact.distanceMeters, 2000);
      expect(exact.canDispatch, isTrue);
      expect(plan(graph, [order], shift: 9).issue, PlanIssue.overtime);
      expect(
        plan(RoadGraph([depot, stop], [outgoing]), [order]).issue,
        PlanIssue.unreachable,
      );

      final lateGraph = RoadGraph(
        [depot, stop],
        [edge('depot', 'stop', 1250), returning],
      );
      final late = planDelivery(
        graph: lateGraph,
        vehicle: const DeliveryVehicle(
          tag: 'bicycle',
          speedKph: 15,
          capacity: 2,
          costPerKm: 2,
        ),
        orders: [order],
        shiftMinutes: 180,
      );
      expect(late.lateCount, 1);
      expect(late.stops.single.mood, CustomerMood.angry);
      expect(late.revenue, -6);
      expect(late.cost, 5);
      expect(late.profit, -11);
      expect(exact.stops.single.mood, CustomerMood.satisfied);
      expect(exact.revenue, 25);

      final early = plan(
        RoadGraph(
          [depot, stop],
          [edge('depot', 'stop', 250), edge('stop', 'depot', 250)],
        ),
        [order],
      );
      expect(early.stops.single.mood, CustomerMood.happy);
      expect(early.revenue, 30);
    },
  );

  test(
    'fragile cargo restricts early legs and does not restrict the empty return',
    () {
      const fragile = DeliveryOrder(
        id: 'fragile',
        destinationNodeId: 'stop',
        type: OrderType.fragile,
        size: 2,
        reward: 50,
        deadlineMinutes: 90,
      );
      final graph = RoadGraph(
        [depot, junction, stop],
        [
          edge('depot', 'stop', 100, rough: true),
          edge('depot', 'junction', 500),
          edge('junction', 'stop', 500),
          edge('stop', 'depot', 100, rough: true),
        ],
      );
      final route = plan(graph, [fragile]);
      expect(route.canDispatch, isTrue);
      expect(route.segments.map((segment) => segment.edge.to), [
        'junction',
        'stop',
        'depot',
      ]);
    },
  );

  test('rejects duplicate nodes and unknown edge endpoints', () {
    expect(() => RoadGraph([depot, stop, stop], []), throwsFormatException);
    expect(
      () => RoadGraph([depot, stop], [edge('stop', 'unknown', 100)]),
      throwsFormatException,
    );
  });
}
