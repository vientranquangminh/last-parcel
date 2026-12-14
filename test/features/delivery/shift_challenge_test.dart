import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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
  final graph = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );

  DeliveryPlan preview(DailyOffers daily, List<DeliveryOrder> orders) =>
      planDelivery(
        graph: daily.graph,
        vehicle: prototypeBicycle,
        orders: orders,
        shiftMinutes: prototypeShiftMinutes,
        pair: daily.pair,
      );

  List<DeliveryOrder> freightRoute(DailyOffers daily) {
    final pair = daily.pair!;
    final first = daily.orders.singleWhere((order) => order.id == pair.firstId);
    final second = daily.orders.singleWhere(
      (order) => order.id == pair.secondId,
    );
    final route = [first, second];
    return preview(daily, route).pairReward > 0 ? route : [second, first];
  }

  test('solo express and paired freight reward different routes', () {
    final daily = generateDay(graph, 3);
    final challenge = daily.challenge;
    final sprint = daily.orders
        .where((order) => order.type == OrderType.express)
        .map((order) => preview(daily, [order]))
        .firstWhere(
          (plan) => challenge.earnedBy(plan).contains(ShiftStamp.sprint),
        );
    final cargo = preview(daily, freightRoute(daily));

    expect(challenge.earnedBy(sprint), {ShiftStamp.cleared, ShiftStamp.sprint});
    expect(challenge.earnedBy(cargo), {ShiftStamp.cleared, ShiftStamp.cargo});
    final persisted = LocalCheckpoint.decode(
      LocalCheckpoint.encode(DeliveryDayState(day: 3, daily: daily)),
      graph,
    );
    expect(persisted.daily!.challenge.sprintMinutes, challenge.sprintMinutes);
    expect(persisted.daily!.challenge.expressSprint, isTrue);
  });

  test(
    'a solo stamp survives retries and the next shift requires a clear',
    () async {
      final daily = generateDay(graph, 6, onTime: 8);
      final directory = Directory.systemTemp.createTempSync('parcel-shifts');
      addTearDown(() => directory.deleteSync(recursive: true));
      final store = LocalCheckpoint(directory);
      final providers = ProviderContainer(
        overrides: [
          residentialRoadGraphProvider.overrideWith((_) async => graph),
          gameSessionProvider.overrideWith(
            (_) async => (
              graph: graph,
              initial: DeliveryDayState(day: 6, onTime: 8, daily: daily),
              store: store,
              cloud: null,
            ),
          ),
        ],
      );
      addTearDown(providers.dispose);
      await providers.read(gameSessionProvider.future);
      await providers.read(residentialRoadGraphProvider.future);
      final game = providers.read(deliveryDayProvider.notifier);
      DeliveryDayState current() => providers.read(deliveryDayProvider);
      final sprintOrder = daily.orders
          .where((order) => order.type == OrderType.express)
          .firstWhere(
            (order) => daily.challenge
                .earnedBy(preview(daily, [order]))
                .contains(ShiftStamp.sprint),
          );

      expect(daily.challenge.requiredOnTime, 2);
      game.toggle(sprintOrder);
      expect(game.dispatch(daily.graph), isTrue);
      game.settle();
      expect(current().todayStamps, {ShiftStamp.sprint});
      expect(store.load(graph).todayStamps, {ShiftStamp.sprint});
      expect(current().canAdvance(daily.challenge), isFalse);
      game.nextDay();
      expect(current().day, 6);

      game.replay();
      expect(current().coins, current().openingCoins);
      for (final order in freightRoute(daily)) {
        game.toggle(order);
      }
      expect(game.dispatch(daily.graph), isTrue);
      game.settle();
      final expectedBalance =
          current().openingCoins + current().dispatchedPlan!.profit;
      expect(current().coins, expectedBalance);
      expect(current().todayStamps, ShiftStamp.values.toSet());
      expect(store.load(graph).todayStamps, ShiftStamp.values.toSet());
      game.settle();
      expect(current().coins, expectedBalance);

      game.nextDay();
      expect(current().day, 7);
      expect(current().todayStamps, isEmpty);
      expect(current().campaignStamps, 3);
      expect(current().coins, current().openingCoins);
      expect(current().coins, greaterThanOrEqualTo(expectedBalance));
    },
  );

  test('legacy summaries keep their payout and can advance without stamps', () {
    final daily = generateDay(graph, 4);
    final route = freightRoute(daily);
    final plan = preview(daily, route);
    final payload =
        jsonDecode(
            LocalCheckpoint.encode(
              DeliveryDayState(
                day: 4,
                daily: daily,
                selected: route,
                dispatchedPlan: plan,
                phase: DeliveryPhase.summary,
                coins: prototypeStartingCoins + plan.profit,
              ),
            ),
          ) as Map<String, dynamic>
          ..['schemaVersion'] = 3
          ..remove('rankedShift')
          ..remove('stamps');
    final restored = LocalCheckpoint.decode(jsonEncode(payload), graph);
    expect(restored.dispatchedPlan, plan);
    expect(restored.rankedShift, isFalse);
    expect(restored.canAdvance(daily.challenge), isTrue);
  });
}
