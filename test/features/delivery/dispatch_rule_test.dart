import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/dispatch_rule.dart';
import 'package:flutter_template/features/delivery/data/model/garage.dart';
import 'package:flutter_template/features/delivery/data/model/prototype_day.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/repository/local_checkpoint.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fleet extends DeliveryDayNotifier {
  @override
  DeliveryDayState build() => DeliveryDayState(
    coins: 100,
    openingCoins: 100,
    garage: const Garage.initial().select(FleetVehicle.scooter),
  );
}

void main() {
  final base = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  final market = prototypeOffers[0];
  final bakery = prototypeOffers[1];
  final flower = prototypeOffers[2];

  DeliveryPlan? auto(
    DispatchRule rule, {
    List<DeliveryOrder> held = const [],
  }) => planAutoDispatch(
    graph: base,
    vehicle: prototypeBicycle,
    rule: rule,
    offers: prototypeOffers,
    reserved: held,
    shiftMinutes: prototypeShiftMinutes,
  );

  test('the rule picks the best on-time route from unreserved orders', () {
    const rule = DispatchRule(vehicle: FleetVehicle.bicycle);
    final route = auto(rule, held: [bakery])!;
    expect(route.stops.map((stop) => stop.order), [flower]);
    expect(route.lateCount, 0);
    expect(route.returnMinutes, lessThanOrEqualTo(rule.returnBy));

    final standard = auto(
      rule.copyWith(orderType: OrderType.standard),
      held: [bakery],
    )!;
    expect(standard.stops.map((stop) => stop.order), [market]);
    expect(auto(rule.copyWith(cargoLimit: 1), held: [bakery, market]), isNull);
    expect(auto(rule.copyWith(returnBy: 30), held: [bakery]), isNull);
    expect(
      auto(rule, held: prototypeOffers),
      isNull,
      reason: 'Every order is already reserved by the manual route.',
    );
  });

  test('dispatch launches the rule once and settles both routes', () {
    final container = ProviderContainer(
      overrides: [deliveryDayProvider.overrideWith(_Fleet.new)],
    );
    addTearDown(container.dispose);
    final controller = container.read(deliveryDayProvider.notifier);
    DeliveryDayState read() => container.read(deliveryDayProvider);

    controller.setRule(const DispatchRule(vehicle: FleetVehicle.van));
    expect(read().rule, isNull);
    controller
      ..setRule(const DispatchRule(vehicle: FleetVehicle.bicycle))
      ..toggle(bakery);
    expect(controller.helperPreview(base)!.stops.single.order, flower);

    expect(controller.dispatch(base), isTrue);
    final helper = read().helperPlan!;
    expect(helper.stops.single.order, flower);
    expect(read().selected, [bakery]);
    controller.setRule(null);
    expect(read().rule, isNotNull);

    controller
      ..settle()
      ..settle();
    final manual = read().dispatchedPlan!;
    final bonus = read().achievements.fold(0, (sum, a) => sum + a.reward);
    expect(read().coins, 100 + bonus + manual.profit + helper.profit);
    expect(read().shiftOnTime, manual.onTimeCount + helper.onTimeCount);

    controller.replay();
    expect(read().coins, 100 + bonus);
    expect(read().helperPlan, isNull);
    expect(read().rule, const DispatchRule(vehicle: FleetVehicle.bicycle));

    controller
      ..setRule(read().rule!.copyWith(paused: true))
      ..toggle(bakery);
    expect(controller.helperPreview(base), isNull);
    expect(controller.dispatch(base), isTrue);
    expect(read().helperPlan, isNull);
  });

  test('checkpoints keep the rule and the auto route in every phase', () {
    final dir = Directory.systemTemp.createTempSync('parcel-rule');
    addTearDown(() => dir.deleteSync(recursive: true));
    final garage = const Garage.initial().select(FleetVehicle.scooter);
    const rule = DispatchRule(
      vehicle: FleetVehicle.bicycle,
      orderType: OrderType.fragile,
      cargoLimit: 2,
      returnBy: 90,
    );
    final manual = planDelivery(
      graph: base,
      vehicle: garage.vehicle,
      orders: [bakery],
      shiftMinutes: prototypeShiftMinutes,
    );
    final helper = auto(rule, held: [bakery])!;
    for (final phase in DeliveryPhase.values) {
      final planning = phase == DeliveryPhase.planning;
      final state = DeliveryDayState(
        garage: garage,
        rule: rule,
        selected: [bakery],
        phase: phase,
        dispatchedPlan: planning ? null : manual,
        helperPlan: planning ? null : helper,
        coins: phase == DeliveryPhase.summary
            ? 50 + manual.profit + helper.profit
            : 50,
      );
      LocalCheckpoint(dir).save(state);
      final restored = LocalCheckpoint(dir).load(base);
      expect(restored.rule, rule);
      expect(restored.helperPlan, state.helperPlan);
      expect(restored.coins, state.coins);
    }

    final saved = jsonDecode(
      File('${dir.path}/guest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(
      () => LocalCheckpoint.decode(
        jsonEncode({
          ...saved,
          'helper': [bakery.id],
        }),
        base,
      ),
      throwsFormatException,
      reason: 'An order cannot ride on both vehicles.',
    );
    expect(
      () => LocalCheckpoint.decode(
        jsonEncode({
          ...saved,
          'rule': ['van', null, 2, 90, false],
        }),
        base,
      ),
      throwsFormatException,
      reason: 'The rule must use an owned vehicle.',
    );
    final older = LocalCheckpoint.decode(
      jsonEncode({
        ...saved,
        'schemaVersion': 5,
        'phase': 'planning',
        'coins': 50,
        'openingCoins': 50,
      }),
      base,
    );
    expect(older.rule, isNull);
    expect(older.helperPlan, isNull);
  });
}
