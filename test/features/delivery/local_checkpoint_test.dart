import 'dart:convert';
import 'dart:io';

import 'package:flutter_template/features/delivery/data/model/daily_offers.dart';
import 'package:flutter_template/features/delivery/data/model/garage.dart';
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
  late Directory dir;
  late LocalCheckpoint store;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('parcel-test');
    store = LocalCheckpoint(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));
  test(
    'restores offers, vehicle, roads, order and settlement across restarts',
    () {
      final garage = const Garage.initial()
          .select(FleetVehicle.scooter)
          .upgrade(Upgrade.capacity);
      final daily = generateDay(base, 16, capacity: 6, onTime: 30);
      final pair = daily.pair!;
      final first = daily.orders.singleWhere(
        (order) => order.id == pair.firstId,
      );
      final second = daily.orders.singleWhere(
        (order) => order.id == pair.secondId,
      );
      final selected = [first, second];
      DeliveryPlan preview() => planDelivery(
        graph: daily.graph,
        vehicle: garage.vehicle,
        orders: selected,
        shiftMinutes: 180,
        pair: pair,
      );
      if (preview().pairReward == 0) {
        selected.setAll(0, [second, first]);
      }
      final plan = preview();
      expect(plan.canDispatch, isTrue);
      expect(plan.pairReward, pair.reward);
      for (final phase in DeliveryPhase.values) {
        final state = DeliveryDayState(
          day: 16,
          onTime: 30,
          phase: phase,
          garage: garage,
          daily: daily,
          selected: selected,
          dispatchedPlan: phase == DeliveryPhase.planning ? null : plan,
          coins: phase == DeliveryPhase.summary ? 50 + plan.profit : 50,
        );
        store.save(state);
        final restored = LocalCheckpoint(dir).load(base);
        expect(restored.phase, phase);
        expect(restored.coins, state.coins);
        expect(restored.garage, garage);
        expect(restored.selected, selected);
        expect(restored.daily!.graph.edges, daily.graph.edges);
        expect(restored.offers, daily.orders);
        expect(restored.daily!.pair, pair);
        expect(restored.dispatchedPlan, state.dispatchedPlan);
      }
    },
  );
  test('recovers a previous save but refuses to overwrite future versions', () {
    store
      ..save(DeliveryDayState())
      ..save(DeliveryDayState());
    final primary = File('${dir.path}/guest.json')..writeAsStringSync('broken');
    final recovered = store.load(base);
    expect(store.recovered, isTrue);
    store.save(recovered);
    primary.writeAsStringSync('{"schemaVersion":6}');
    expect(() => store.load(base), throwsA(isA<UnsupportedCheckpoint>()));
  });
  test('unrecoverable data never becomes a blank profile', () {
    File('${dir.path}/guest.json').writeAsStringSync('{}');
    expect(() => store.load(base), throwsA(isA<FileSystemException>()));
  });
}
