import 'package:equatable/equatable.dart';

import '../model/daily_offers.dart';
import '../model/delivery_plan.dart';
import '../model/prototype_day.dart';

enum DeliveryPhase { planning, delivering, summary }

class DeliveryDayState extends Equatable {
  DeliveryDayState({
    List<DeliveryOrder> selected = const [],
    this.phase = DeliveryPhase.planning,
    this.dispatchedPlan,
    this.day = 1,
    this.daily,
    this.openingCoins = prototypeStartingCoins,
    this.coins = prototypeStartingCoins,
  }) : selected = List.unmodifiable(selected);

  final List<DeliveryOrder> selected;
  final DeliveryPhase phase;
  final DeliveryPlan? dispatchedPlan;
  final int coins;
  final int day;
  final DailyOffers? daily;
  final int openingCoins;
  List<DeliveryOrder> get offers => daily?.orders ?? prototypeOffers;

  DeliveryDayState update({
    List<DeliveryOrder>? selected,
    DeliveryPhase? phase,
    DeliveryPlan? dispatchedPlan,
    int? coins,
  }) => DeliveryDayState(
    day: day,
    daily: daily,
    openingCoins: openingCoins,
    selected: selected ?? this.selected,
    phase: phase ?? this.phase,
    dispatchedPlan: dispatchedPlan ?? this.dispatchedPlan,
    coins: coins ?? this.coins,
  );

  @override
  List<Object?> get props => [
    selected,
    phase,
    dispatchedPlan,
    coins,
    day,
    daily,
    openingCoins,
  ];
}
