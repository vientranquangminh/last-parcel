import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/achievement.dart';
import 'package:flutter_template/features/delivery/data/model/city_project.dart';
import 'package:flutter_template/features/delivery/data/model/daily_offers.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/prototype_day.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/model/shift_challenge.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/repository/local_checkpoint.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  final market = prototypeOffers[0];
  final bakery = prototypeOffers[1];

  ProviderContainer start(DeliveryDayState initial) {
    final container = ProviderContainer(
      overrides: [
        gameSessionProvider.overrideWith(
          (ref) async =>
              (graph: base, store: null, cloud: null, initial: initial),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('shift records reach the matching achievements', () {
    final rainy = planDelivery(
      graph: base,
      vehicle: prototypeBicycle,
      orders: [bakery],
      shiftMinutes: prototypeShiftMinutes,
    );
    final reached = achievementsForShift((
      plan: rainy,
      helper: null,
      stamps: ShiftStamp.values.toSet(),
      bestProfit: rainy.profit,
      event: DayEvent.rain,
    ));
    expect(
      reached,
      containsAll([
        Achievement.firstClear,
        Achievement.fullStamps,
        Achievement.perfectRoute,
      ]),
    );
    expect(reached.contains(Achievement.rainRunner), rainy.lateCount == 0);
    expect(
      achievementsForShift((
        plan: rainy,
        helper: rainy,
        stamps: const {},
        bestProfit: rainy.profit + 1,
        event: DayEvent.rushHour,
      )),
      {Achievement.rushHourExpress, Achievement.fleetRoute},
    );
    expect(achievementsForProgress(30, District.industrial), {
      Achievement.commercialOpen,
      Achievement.industrialOpen,
      Achievement.campaignDay30,
    });
    expect(achievementsForProgress(5, District.residential), isEmpty);
  });

  test('achievements pay once and survive replays', () async {
    final container = start(DeliveryDayState());
    await container.read(gameSessionProvider.future);
    final controller = container.read(deliveryDayProvider.notifier);
    DeliveryDayState read() => container.read(deliveryDayProvider);
    controller
      ..toggle(bakery)
      ..toggle(market);
    expect(controller.dispatch(base), isTrue);
    controller.settle();
    final first = read();
    expect(
      first.achievements,
      containsAll([Achievement.firstClear, Achievement.perfectRoute]),
    );
    expect(first.fresh, isNotEmpty);
    final reward = first.fresh.fold(0, (sum, item) => sum + item.reward);
    expect(first.openingCoins, 50 + reward);
    expect(first.coins, 50 + reward + first.shiftProfit);

    controller.replay();
    expect(read().coins, 50 + reward);
    expect(read().fresh, isEmpty);
    controller
      ..toggle(bakery)
      ..toggle(market);
    expect(controller.dispatch(base), isTrue);
    controller.settle();
    expect(read().fresh, isEmpty);
    expect(read().coins, 50 + reward + read().shiftProfit);
  });

  test('building the greenway unlocks its achievement', () async {
    final container = start(DeliveryDayState(coins: 200, openingCoins: 200));
    await container.read(gameSessionProvider.future);
    container
        .read(deliveryDayProvider.notifier)
        .buildProject(CityProject.greenway);
    final day = container.read(deliveryDayProvider);
    expect(day.fresh, [Achievement.greenwayBuilt]);
    expect(day.coins, 200 - 180 + Achievement.greenwayBuilt.reward);
  });

  test('checkpoints keep unlocked achievements', () {
    final dir = Directory.systemTemp.createTempSync('parcel-achievement');
    addTearDown(() => dir.deleteSync(recursive: true));
    const unlocked = {Achievement.firstClear, Achievement.greenwayBuilt};
    LocalCheckpoint(dir).save(DeliveryDayState(achievements: unlocked));
    expect(LocalCheckpoint(dir).load(base).achievements, unlocked);
    final legacy = jsonDecode(
      File('${dir.path}/guest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    legacy['schemaVersion'] = 7;
    expect(
      LocalCheckpoint.decode(jsonEncode(legacy), base).achievements,
      isEmpty,
    );
    legacy
      ..['schemaVersion'] = 8
      ..['achievements'] = ['firstClear', 'firstClear'];
    expect(
      () => LocalCheckpoint.decode(jsonEncode(legacy), base),
      throwsFormatException,
    );
  });
}
