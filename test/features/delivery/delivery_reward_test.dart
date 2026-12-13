import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_reward.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/repository/local_checkpoint.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('both rewards survive reopen and cannot be credited twice', () async {
    final graph = RoadGraph.fromJson(
      jsonDecode(
        File('assets/delivery/residential_graph.json').readAsStringSync(),
      ),
    );
    final directory = Directory.systemTemp.createTempSync();
    addTearDown(() => directory.deleteSync(recursive: true));
    final store = LocalCheckpoint(directory);
    Future<ProviderContainer> play() async {
      final container = ProviderContainer(
        overrides: [
          gameSessionProvider.overrideWith(
            (_) async => (
              graph: graph,
              store: store,
              initial: store.load(graph),
              cloud: null,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(gameSessionProvider.future);
      return container;
    }

    final original = await play();
    final game = original.read(deliveryDayProvider.notifier);
    DeliveryDayState state() => original.read(deliveryDayProvider);
    final planning = state();
    expect(
      game.claimReward(DeliveryReward.vipContract, planning, graph),
      isTrue,
    );
    expect(
      game.claimReward(DeliveryReward.vipContract, planning, graph),
      isFalse,
    );
    expect(state().offers, hasLength(4));
    game.toggle(state().offers.last);
    expect(game.dispatch(graph), isTrue);
    game.settle();
    final summary = state();
    final before = summary.coins;
    expect(
      game.claimReward(DeliveryReward.doubleProfit, summary, graph),
      isTrue,
    );
    expect(
      game.claimReward(DeliveryReward.doubleProfit, summary, graph),
      isFalse,
    );
    expect(state().coins, before + summary.dispatchedPlan!.profit);

    final reopened = await play();
    final after = reopened.read(deliveryDayProvider);
    final controller = reopened.read(deliveryDayProvider.notifier);
    expect(after.coins, state().coins);
    expect(after.vipClaimed, isTrue);
    expect(after.doubledProfit, isTrue);
    expect(
      controller.claimReward(DeliveryReward.doubleProfit, after, graph),
      isFalse,
    );
    controller.replay();
    expect(controller.canEarn(DeliveryReward.vipContract, graph), isFalse);
  });
}
