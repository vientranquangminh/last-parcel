import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/city_project.dart';
import 'package:flutter_template/features/delivery/data/model/daily_offers.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/garage.dart';
import 'package:flutter_template/features/delivery/data/model/prototype_day.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/repository/local_checkpoint.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _FundedDay extends DeliveryDayNotifier {
  @override
  DeliveryDayState build() => DeliveryDayState(coins: 200, openingCoins: 200);
}

void main() {
  final base = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  const bakery = DeliveryOrder(
    id: 'bakery',
    destinationNodeId: 'bakery',
    type: OrderType.standard,
    size: 1,
    reward: 40,
    deadlineMinutes: 32,
  );

  DeliveryPlan plan(RoadGraph graph, DeliveryVehicle vehicle) => planDelivery(
    graph: graph,
    vehicle: vehicle,
    orders: const [bakery],
    shiftMinutes: prototypeShiftMinutes,
  );

  test('the greenway shortens light vehicles and keeps vans on streets', () {
    final built = withCityProjects(base, {CityProject.greenway});
    final bike = plan(base, prototypeBicycle);
    final bikeWithGreenway = plan(built, prototypeBicycle);
    expect(bike.stops.single.isOnTime, isFalse);
    expect(bikeWithGreenway.stops.single.isOnTime, isTrue);
    expect(
      bikeWithGreenway.segments.map((segment) => segment.edge.id),
      contains(CityProject.greenway.edgeIds.first),
    );
    final van = FleetVehicle.van.spec;
    expect(plan(built, van), plan(base, van));
    final saving = bestProjectSaving(
      base,
      CityProject.greenway,
      vehicleSpeedKph: prototypeBicycle.speedKph,
      vehicleTag: prototypeBicycle.tag,
      destinations: const ['bakery', 'park', 'market'],
    );
    expect(saving?.nodeId, isIn(['bakery', 'park']));
    expect(saving!.after, lessThan(saving.before));
    expect(
      bestProjectSaving(
        base,
        CityProject.greenway,
        vehicleSpeedKph: van.speedKph,
        vehicleTag: van.tag,
        destinations: const ['bakery', 'park'],
      ),
      isNull,
    );
  });

  test('generated deadlines ignore the greenway so it stays an advantage', () {
    final day = generateDay(base, 5, onTime: 3);
    expect(
      day.graph.edges.map((edge) => edge.id),
      isNot(contains(CityProject.greenway.edgeIds.first)),
    );
    final state = DeliveryDayState(
      day: 5,
      daily: day,
      projects: const {CityProject.greenway},
    );
    expect(
      state.roadsFor(base).edges.map((edge) => edge.id),
      containsAll(CityProject.greenway.edgeIds),
    );
  });

  test('building spends coins once and survives a replay', () {
    final container = ProviderContainer(
      overrides: [deliveryDayProvider.overrideWith(_FundedDay.new)],
    );
    addTearDown(container.dispose);
    final controller = container.read(deliveryDayProvider.notifier);
    DeliveryDayState read() => container.read(deliveryDayProvider);
    controller
      ..buildProject(CityProject.greenway)
      ..buildProject(CityProject.greenway);
    expect(read().coins, 50);
    expect(read().openingCoins, 50);
    expect(read().projects, {CityProject.greenway});
    controller.toggle(prototypeOffers[1]);
    final roads = read().roadsFor(base);
    expect(controller.dispatch(roads), isTrue);
    controller
      ..settle()
      ..replay();
    expect(read().coins, read().openingCoins);
    expect(read().openingCoins, greaterThanOrEqualTo(50));
    expect(read().projects, {CityProject.greenway});
  });

  test('checkpoints keep built projects and their routes', () {
    final dir = Directory.systemTemp.createTempSync('parcel-project');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = LocalCheckpoint(dir);
    final daily = generateDay(base, 5, onTime: 3);
    final projects = {CityProject.greenway};
    final roads = withCityProjects(daily.graph, projects);
    final order = daily.orders.firstWhere(
      (order) => order.size <= prototypeBicycle.capacity,
    );
    final route = planDelivery(
      graph: roads,
      vehicle: prototypeBicycle,
      orders: [order],
      shiftMinutes: prototypeShiftMinutes,
      pair: daily.pair,
    );
    expect(route.canDispatch, isTrue);
    store.save(
      DeliveryDayState(
        day: 5,
        onTime: 3,
        daily: daily,
        projects: projects,
        selected: [order],
        phase: DeliveryPhase.delivering,
        dispatchedPlan: route,
        coins: 20,
        openingCoins: 20,
      ),
    );
    final restored = LocalCheckpoint(dir).load(base);
    expect(restored.projects, projects);
    expect(restored.dispatchedPlan, route);

    final legacy =
        (jsonDecode(File('${dir.path}/guest.json').readAsStringSync())
              as Map<String, dynamic>)
          ..['schemaVersion'] = 4
          ..['phase'] = 'planning'
          ..['selected'] = <String>[]
          ..['projects'] = ['greenway'];
    final older = LocalCheckpoint.decode(jsonEncode(legacy), base);
    expect(older.projects, isEmpty);
    legacy
      ..['schemaVersion'] = 5
      ..['projects'] = ['greenway', 'greenway'];
    expect(
      () => LocalCheckpoint.decode(jsonEncode(legacy), base),
      throwsFormatException,
    );
  });
}
