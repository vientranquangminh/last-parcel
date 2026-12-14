import 'dart:math' as math;

import 'delivery_plan.dart';
import 'delivery_reward.dart';
import 'prototype_day.dart';
import 'road_graph.dart';

enum ShiftStamp { cleared, cargo, sprint }

class ShiftChallenge {
  const ShiftChallenge._({
    required this.requiredOnTime,
    required this.cargoUnits,
    required this.usePair,
    required this.sprintStops,
    required this.soloSprint,
    required this.expressSprint,
    required this.sprintMinutes,
  });

  factory ShiftChallenge.forOffers(
    RoadGraph graph,
    List<DeliveryOrder> orders, {
    DeliveryPair? pair,
    int day = 1,
  }) {
    final small = orders.where(
      (order) =>
          order.destinationNodeId != vipDestination &&
          order.size <= prototypeBicycle.capacity,
    );
    double? quickestSingle;
    double? quickestPair;
    double? quickestExpress;
    var cargo = 0;

    for (final first in small) {
      final single = _cleanBikePlan(graph, [first]);
      if (single == null) continue;
      quickestSingle = math.min(
        quickestSingle ?? double.infinity,
        single.returnMinutes,
      );
      if (first.type == OrderType.express) {
        quickestExpress = math.min(
          quickestExpress ?? double.infinity,
          single.returnMinutes,
        );
      }
      cargo = math.max(cargo, single.load);
      for (final second in small) {
        if (first.id == second.id ||
            first.size + second.size > prototypeBicycle.capacity) {
          continue;
        }
        final route = _cleanBikePlan(graph, [first, second]);
        if (route == null) continue;
        quickestPair = math.min(
          quickestPair ?? double.infinity,
          route.returnMinutes,
        );
        cargo = math.max(cargo, route.load);
      }
    }

    final solo = day % 3 == 0;
    final express = solo && quickestExpress != null;
    return ShiftChallenge._(
      requiredOnTime: day >= 4 && quickestPair != null ? 2 : 1,
      cargoUnits: cargo,
      usePair: pair != null,
      soloSprint: solo,
      expressSprint: express,
      sprintStops: !solo && quickestPair != null ? 2 : 1,
      sprintMinutes:
          (solo
                  ? quickestExpress ?? quickestSingle
                  : quickestPair ?? quickestSingle)
              ?.ceil(),
    );
  }

  final int requiredOnTime;
  final int cargoUnits;
  final bool usePair;
  final int sprintStops;
  final bool soloSprint;
  final bool expressSprint;
  final int? sprintMinutes;

  bool get canClear => sprintMinutes != null;

  Set<ShiftStamp> earnedBy(DeliveryPlan? plan) {
    if (plan == null || !plan.canDispatch || plan.onTimeCount == 0) return {};
    final regularStops = plan.stops.where(
      (stop) => stop.order.destinationNodeId != vipDestination,
    );
    final clean = plan.lateCount == 0;
    final deadline = sprintMinutes;
    final matchesSprint = soloSprint
        ? plan.stops.length == 1 &&
              regularStops.length == 1 &&
              (!expressSprint ||
                  regularStops.single.order.type == OrderType.express)
        : regularStops.length >= sprintStops;
    return {
      if (plan.onTimeCount >= requiredOnTime) ShiftStamp.cleared,
      if (clean &&
          (usePair
              ? plan.pairReward > 0
              : cargoUnits > 0 &&
                    regularStops.fold(
                          0,
                          (load, stop) => load + stop.order.size,
                        ) >=
                        cargoUnits))
        ShiftStamp.cargo,
      if (clean &&
          deadline != null &&
          matchesSprint &&
          plan.returnMinutes <= deadline)
        ShiftStamp.sprint,
    };
  }

  static DeliveryPlan? _cleanBikePlan(
    RoadGraph graph,
    List<DeliveryOrder> orders,
  ) {
    final plan = planDelivery(
      graph: graph,
      vehicle: prototypeBicycle,
      orders: orders,
      shiftMinutes: prototypeShiftMinutes,
    );
    return plan.canDispatch && plan.lateCount == 0 ? plan : null;
  }
}
