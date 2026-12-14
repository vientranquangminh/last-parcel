import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/garage.dart';
import 'package:flutter_template/features/delivery/data/model/prototype_day.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _FundedDay extends DeliveryDayNotifier {
  @override
  DeliveryDayState build() => DeliveryDayState(coins: 400, openingCoins: 400);
}

void main() {
  test('upgrades are capped and belong to each vehicle', () {
    var garage = const Garage.initial();
    expect(garage.price(Upgrade.efficiency), isNull);
    for (var i = 0; i < 4; i++) {
      garage = garage.upgrade(Upgrade.capacity);
    }
    expect(garage.vehicle.capacity, 5);
    expect(garage.price(Upgrade.capacity), isNull);
    final van = garage.select(FleetVehicle.van).upgrade(Upgrade.efficiency);
    expect(van.vehicle.capacity, 10);
    expect(van.vehicle.costPerKm, 1.8);
    expect(van.select(FleetVehicle.bicycle).vehicle.capacity, 5);
  });
  test('purchase, preview, dispatch and replay preserve the right balance', () {
    final graph = RoadGraph.fromJson(
      jsonDecode(
        File('assets/delivery/residential_graph.json').readAsStringSync(),
      ),
    );
    final container = ProviderContainer(
      overrides: [deliveryDayProvider.overrideWith(_FundedDay.new)],
    );
    addTearDown(container.dispose);
    final controller = container.read(deliveryDayProvider.notifier);
    DeliveryDayState read() => container.read(deliveryDayProvider);
    controller.selectVehicle(FleetVehicle.van);
    expect(read().coins, 400);
    controller
      ..selectVehicle(FleetVehicle.scooter)
      ..selectVehicle(FleetVehicle.bicycle)
      ..selectVehicle(FleetVehicle.scooter)
      ..toggle(prototypeOffers.first);
    expect(read().coins, 150);
    final original = controller.preview(graph);
    expect(original.cost, greaterThan(0));
    controller.upgrade(Upgrade.speed);
    expect(
      controller.preview(graph).returnMinutes,
      lessThan(original.returnMinutes),
    );
    expect(controller.dispatch(graph), isTrue);
    controller.selectVehicle(FleetVehicle.bicycle);
    expect(read().garage.active, FleetVehicle.scooter);
    controller
      ..settle()
      ..replay();
    expect(read().coins, 90);
    expect(read().garage.level(Upgrade.speed), 1);
  });
}
