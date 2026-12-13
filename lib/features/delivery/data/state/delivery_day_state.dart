import 'package:equatable/equatable.dart';

import '../model/delivery_plan.dart';
import '../model/prototype_day.dart';

enum DeliveryPhase { planning, delivering, summary }

class DeliveryDayState extends Equatable {
  DeliveryDayState({
    List<DeliveryOrder> selected = const [],
    this.phase = DeliveryPhase.planning,
    this.dispatchedPlan,
    this.coins = prototypeStartingCoins,
  }) : selected = List.unmodifiable(selected);

  final List<DeliveryOrder> selected;
  final DeliveryPhase phase;
  final DeliveryPlan? dispatchedPlan;
  final int coins;

  @override
  List<Object?> get props => [selected, phase, dispatchedPlan, coins];
}
