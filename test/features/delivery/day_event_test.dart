import 'dart:convert';
import 'dart:io';

import 'package:flutter_template/features/delivery/data/model/daily_offers.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/repository/local_checkpoint.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  int dayWith(DayEvent event) =>
      [for (var day = 4; day <= 60; day++) day]
          .firstWhere((day) => DayEvent.forDay(day) == event);

  test('events start after the tutorial and vary across the campaign', () {
    for (var day = 1; day < 4; day++) {
      expect(DayEvent.forDay(day), isNull);
    }
    final events = {for (var day = 4; day <= 30; day++) DayEvent.forDay(day)};
    expect(events, containsAll([...DayEvent.values, null]));
    expect(DayEvent.forDay(12), DayEvent.forDay(12));
  });

  test('rain slows every road and pays more for fragile parcels', () {
    final day = dayWith(DayEvent.rain);
    final dry = generateDay(base, day, seed: 99);
    final wet = generateDay(base, day);
    expect(wet.event, DayEvent.rain);
    expect(
      wet.graph.edges.every((edge) => edge.trafficMultiplier >= 1.25),
      isTrue,
    );
    for (final order in wet.orders.where((o) => o.type == OrderType.fragile)) {
      expect(order.reward, greaterThanOrEqualTo(70));
    }
    expect(
      dry.graph.edges.any((edge) => edge.trafficMultiplier < 1.25),
      isTrue,
    );
    final plain = base.edges.first;
    final soaked = DayEvent.rain.apply(base).edges.first;
    expect(DayEvent.isJammed(soaked, DayEvent.rain), isFalse);
    expect(DayEvent.isJammed(soaked, null), isTrue);
    expect(DayEvent.isJammed(plain, null), isFalse);
  });

  test('rush hour jams main roads and adds an express order', () {
    final day = dayWith(DayEvent.rushHour);
    final rush = generateDay(base, day, onTime: 30);
    expect(rush.event, DayEvent.rushHour);
    final main = rush.graph.edges.where(
      (edge) => edge.baseSpeedKph >= DayEvent.mainRoadKph,
    );
    expect(main.every((edge) => edge.trafficMultiplier >= 1.6), isTrue);
    expect(
      rush.orders.where((order) => order.type == OrderType.express).length,
      greaterThanOrEqualTo(2),
    );
  });

  test('market day doubles the pair bonus and the save keeps the event', () {
    final day = dayWith(DayEvent.marketDay);
    final market = generateDay(base, day, onTime: 30);
    expect(market.event, DayEvent.marketDay);
    if (market.pair case final pair?) {
      expect(pair.reward, greaterThanOrEqualTo(40));
    }
    final dir = Directory.systemTemp.createTempSync('parcel-event');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = LocalCheckpoint(dir)
      ..save(DeliveryDayState(day: day, onTime: 30, daily: market));
    expect(store.load(base).daily!.event, DayEvent.marketDay);
    final legacy = jsonDecode(
      File('${dir.path}/guest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    legacy['schemaVersion'] = 6;
    expect(
      LocalCheckpoint.decode(jsonEncode(legacy), base).daily!.event,
      isNull,
    );
  });

  test('every campaign day can still be cleared by bicycle', () {
    for (var day = 2; day <= 30; day++) {
      final onTime = day * 2;
      final offers = generateDay(base, day, onTime: onTime);
      expect(offers.orders.length, greaterThanOrEqualTo(3), reason: 'day $day');
      expect(offers.challenge.canClear, isTrue, reason: 'day $day');
    }
  });
}
