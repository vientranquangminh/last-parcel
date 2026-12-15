import 'delivery_plan.dart';
import 'prototype_day.dart';
import 'road_graph.dart';

enum DeliveryReward { doubleProfit, vipContract, trialHint, careerBoost }

const vipDestination = 'center';

DeliveryOrder? vipOffer(int day, RoadGraph graph) {
  final order = DeliveryOrder(
    id: 'vip-$day',
    destinationNodeId: vipDestination,
    type: OrderType.express,
    size: 1,
    reward: 65,
    deadlineMinutes: 75,
  );
  final plan = planDelivery(
    graph: graph,
    vehicle: prototypeBicycle,
    orders: [order],
    shiftMinutes: prototypeShiftMinutes,
  );
  return plan.canDispatch && plan.stops.single.isOnTime ? order : null;
}
