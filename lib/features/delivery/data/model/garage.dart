import 'package:equatable/equatable.dart';

import 'delivery_plan.dart';
import 'prototype_day.dart';

enum FleetVehicle {
  bicycle(prototypeBicycle, 0),
  scooter(
    DeliveryVehicle(tag: 'scooter', speedKph: 35, capacity: 5, costPerKm: 1),
    250,
  ),
  van(
    DeliveryVehicle(tag: 'van', speedKph: 30, capacity: 10, costPerKm: 2),
    1200,
  );

  const FleetVehicle(this.spec, this.price);
  final DeliveryVehicle spec;
  final int price;
}

enum Upgrade { capacity, speed, efficiency }

class Garage extends Equatable {
  const Garage.initial()
    : active = FleetVehicle.bicycle,
      owned = const {FleetVehicle.bicycle},
      levels = const {};
  Garage._(
    this.active,
    Set<FleetVehicle> owned,
    Map<(FleetVehicle, Upgrade), int> levels,
  ) : owned = Set.unmodifiable(owned),
      levels = Map.unmodifiable(levels);

  final FleetVehicle active;
  final Set<FleetVehicle> owned;
  final Map<(FleetVehicle, Upgrade), int> levels;

  int level(Upgrade upgrade) => levels[(active, upgrade)] ?? 0;
  int? price(Upgrade upgrade) {
    if (level(upgrade) >= 3 ||
        (upgrade == Upgrade.efficiency && active.spec.costPerKm == 0)) {
      return null;
    }
    final prices = switch (upgrade) {
      Upgrade.capacity => const [170, 310, 490],
      Upgrade.speed => const [60, 110, 185],
      Upgrade.efficiency => const [45, 80, 135],
    };
    return prices[level(upgrade)];
  }

  DeliveryVehicle get vehicle {
    final spec = active.spec;
    return DeliveryVehicle(
      tag: spec.tag,
      capacity: spec.capacity + level(Upgrade.capacity),
      speedKph: spec.speedKph * (1 + .05 * level(Upgrade.speed)),
      costPerKm: spec.costPerKm * (1 - .10 * level(Upgrade.efficiency)),
    );
  }

  int get maxCapacity => owned
      .map((v) => v.spec.capacity + (levels[(v, Upgrade.capacity)] ?? 0))
      .reduce((a, b) => a > b ? a : b);

  DeliveryVehicle get fastestStockVehicle => owned
      .map((vehicle) => vehicle.spec)
      .reduce((a, b) => a.speedKph >= b.speedKph ? a : b);

  Garage select(FleetVehicle target) =>
      Garage._(target, {...owned, target}, levels);
  Garage upgrade(Upgrade upgrade) => price(upgrade) == null
      ? this
      : Garage._(active, owned, {
          ...levels,
          (active, upgrade): level(upgrade) + 1,
        });

  @override
  List<Object> get props => [active, owned, levels];
}
