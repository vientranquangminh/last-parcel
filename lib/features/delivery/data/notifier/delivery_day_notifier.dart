import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../gen/assets.gen.dart';
import '../model/delivery_plan.dart';
import '../model/prototype_day.dart';
import '../model/road_graph.dart';
import '../state/delivery_day_state.dart';

final residentialRoadGraphProvider = FutureProvider<RoadGraph>((ref) async {
  final raw = await rootBundle.loadString(Assets.delivery.residentialGraph);
  final graph = RoadGraph.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  final hasInvalidOffer = prototypeOffers.any((order) {
    final node = graph.nodes[order.destinationNodeId];
    return node?.kind != RoadNodeKind.delivery ||
        node?.districtId != graph.depot.districtId;
  });
  if (hasInvalidOffer) {
    throw const FormatException(
      'An order has no delivery stop in the prototype district.',
    );
  }
  final bike = prototypeBicycle;
  if (!graph.canServeDistrict(
    graph.depot.districtId,
    vehicleSpeedKph: bike.speedKph,
    vehicleTag: bike.tag,
  )) {
    throw const FormatException('The prototype district is unreachable.');
  }
  return graph;
});

final deliveryDayProvider =
    NotifierProvider<DeliveryDayNotifier, DeliveryDayState>(
      DeliveryDayNotifier.new,
    );

class DeliveryDayNotifier extends Notifier<DeliveryDayState> {
  @override
  DeliveryDayState build() => DeliveryDayState();

  void toggle(DeliveryOrder order) {
    if (state.phase != DeliveryPhase.planning ||
        !prototypeOffers.contains(order)) {
      return;
    }
    final selected = [...state.selected];
    if (!selected.remove(order)) selected.add(order);
    state = DeliveryDayState(selected: selected);
  }

  void moveEarlier(DeliveryOrder order) {
    if (state.phase != DeliveryPhase.planning) return;
    final index = state.selected.indexOf(order);
    if (index <= 0) return;
    final selected = [...state.selected]
      ..removeAt(index)
      ..insert(index - 1, order);
    state = DeliveryDayState(selected: selected);
  }

  DeliveryPlan preview(RoadGraph graph) => planDelivery(
    graph: graph,
    vehicle: prototypeBicycle,
    orders: state.selected,
    shiftMinutes: prototypeShiftMinutes,
  );

  bool dispatch(RoadGraph graph) {
    if (state.phase != DeliveryPhase.planning) return false;
    final plan = preview(graph);
    if (!plan.canDispatch) return false;
    state = DeliveryDayState(
      selected: state.selected,
      phase: DeliveryPhase.delivering,
      dispatchedPlan: plan,
      coins: state.coins,
    );
    return true;
  }

  void settle() {
    final plan = state.dispatchedPlan;
    if (state.phase != DeliveryPhase.delivering || plan == null) return;
    state = DeliveryDayState(
      selected: state.selected,
      phase: DeliveryPhase.summary,
      dispatchedPlan: plan,
      coins: math.max(0, state.coins + plan.profit),
    );
  }

  void replay() {
    if (state.phase == DeliveryPhase.summary) state = DeliveryDayState();
  }
}
