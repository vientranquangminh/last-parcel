import 'dart:convert';
import 'dart:io';

import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/garage.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/model/rush_shift.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final graph = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ) as Map<String, dynamic>,
  );
  final vehicle = FleetVehicle.scooter.spec;
  final level = RushLevel.all.first;

  RushShift start([RushLevel? which]) =>
      RushShift.start(which ?? level, graph, vehicle);

  RushShift untilOffer(RushShift shift) {
    while (shift.offers.isEmpty && !shift.isOver) {
      shift = shift.advance(.25);
    }
    return shift;
  }

  test('every level schedules the same orders and closures each time', () {
    for (final level in RushLevel.all) {
      final first = scheduleRush(level, graph, vehicle);
      final second = scheduleRush(level, graph, vehicle);
      expect(first.parcels, second.parcels);
      expect(first.roadblocks, second.roadblocks);
      expect(first.roadblocks, hasLength(level.roadblocks));
      expect(
        first.parcels.every((parcel) => parcel.spawnAt < level.shiftMinutes),
        isTrue,
      );
    }
  });

  test('an idle courier earns nothing and misses every offer', () {
    final shift = start().advance(level.shiftMinutes + 5);
    expect(shift.isOver, isTrue);
    expect(shift.score, 0);
    expect(shift.stars, 0);
    expect(shift.missed, shift.schedule.parcels.length);
  });

  test('accepted parcels load at the depot and wait for Go', () {
    var shift = untilOffer(start());
    final offer = shift.offers.first;
    shift = shift.accept(offer.order.id).advance(1.5);
    expect(shift.loaded, [offer]);
    expect(shift.waiting, isEmpty);
    expect(shift.isParked, isTrue);
    expect(shift.canDispatch, isTrue);
    expect(shift.route, isEmpty);
    shift = shift.advance(3);
    expect(shift.isParked, isTrue, reason: 'The courier waits for Go.');
    shift = shift.dispatch();
    expect(shift.route.last.edge.to, offer.order.destinationNodeId);
    while (shift.delivered.isEmpty) {
      shift = shift.advance(.25);
    }
    final delivery = shift.delivered.single;
    expect(delivery.parcel, offer);
    expect(delivery.stop.mood, CustomerMood.happy);
    expect(shift.cost, greaterThan(0));
    expect(shift.score, delivery.stop.earned - shift.cost);
    expect(shift.target, graph.depot.id);
  });

  test('offers expire when nobody takes them', () {
    var shift = untilOffer(start());
    final offer = shift.offers.first;
    shift = shift.advance(RushParcel.offerMinutes + .5);
    expect(shift.offers, isNot(contains(offer)));
    expect(shift.missed, greaterThan(0));
    expect(shift.accept(offer.order.id), shift);
  });

  test('the player can choose which parcel goes first', () {
    var shift = start();
    while (shift.offers.length + shift.waiting.length < 2) {
      shift = shift.advance(.25);
      for (final offer in shift.offers) {
        shift = shift.accept(offer.order.id);
      }
    }
    shift = shift.advance(1.5);
    expect(shift.loaded.length, greaterThanOrEqualTo(2));
    final last = shift.loaded.last;
    shift = shift.prioritize(last.order.id);
    expect(shift.loaded.first, last);
    expect(shift.target, last.order.destinationNodeId);
  });

  test('a courier sent back turns for the depot', () {
    var shift = untilOffer(start());
    shift = shift.accept(shift.offers.first.order.id).advance(1.5).dispatch();
    shift = shift.advance(1.5);
    expect(shift.isParked, isFalse);
    shift = shift.returnToDepot();
    expect(shift.target, graph.depot.id);
    while (!shift.isParked) {
      shift = shift.advance(.25);
    }
    expect(shift.returning, isFalse);
    expect(shift.loaded, isNotEmpty);
  });

  test('routes avoid roads closed by a roadblock', () {
    final hard = RushLevel.all.last;
    var shift = start(hard);
    final block = shift.schedule.roadblocks.first;
    shift = shift.advance(block.start + .01);
    expect(shift.activeRoadblocks, contains(block));
    final closed = shift.graph.edges.where(block.covers);
    expect(closed.every((edge) => edge.isClosed), isTrue);
    expect(
      shift.graph.shortestPath(
        block.from,
        block.to,
        vehicleSpeedKph: vehicle.speedKph,
        vehicleTag: vehicle.tag,
      ),
      isNot(anyElement(predicate<RoadEdge>(block.covers))),
    );
    shift = shift.advance(block.end - shift.now + .01);
    expect(shift.activeRoadblocks, isNot(contains(block)));
  });

  test('parcels still owed at the end of the shift are refunded', () {
    var shift = untilOffer(start());
    final offer = shift.offers.first;
    shift = shift.accept(offer.order.id).advance(level.shiftMinutes);
    expect(shift.isOver, isTrue);
    expect(shift.undelivered, [offer]);
    expect(shift.unfinishedPenalty, offer.order.reward ~/ 4);
    expect(shift.score, -(offer.order.reward ~/ 4));
  });

  test('stars follow the level goals', () {
    expect(level.starsFor(level.stars.first - 1), 0);
    expect(level.starsFor(level.stars[1]), 2);
    expect(level.starsFor(level.stars.last + 100), 3);
  });
}
