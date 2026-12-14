import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../gen/assets.gen.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/garage.dart';
import '../../data/model/prototype_day.dart';
import '../../data/model/road_graph.dart';
import '../../data/notifier/delivery_day_notifier.dart';

String vehicleName(BuildContext context, FleetVehicle vehicle) {
  final strings = context.localization;
  return switch (vehicle) {
    FleetVehicle.bicycle => strings.bikeName,
    FleetVehicle.scooter => strings.scooterName,
    FleetVehicle.van => strings.vanName,
  };
}

Widget vehicleSprite(BuildContext context, FleetVehicle vehicle) {
  final asset = switch (vehicle) {
    FleetVehicle.bicycle => Assets.delivery.courierSprite,
    FleetVehicle.scooter => Assets.delivery.scooter,
    FleetVehicle.van => Assets.delivery.van,
  };
  return asset.image(
    fit: BoxFit.contain,
    semanticLabel: vehicleName(context, vehicle),
  );
}

class GaragePanel extends ConsumerWidget {
  const GaragePanel({super.key, required this.graph, required this.plan});

  final RoadGraph graph;
  final DeliveryPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(deliveryDayProvider);
    final garage = day.garage;
    final notifier = ref.read(deliveryDayProvider.notifier);
    final strings = context.localization;
    Widget title(String name, DeliveryVehicle alternative) {
      final preview = day.selected.isEmpty
          ? null
          : planDelivery(
              graph: graph,
              vehicle: alternative,
              orders: day.selected,
              shiftMinutes: prototypeShiftMinutes,
            );
      final hasImpact =
          preview != null &&
          preview.canDispatch &&
          (!plan.canDispatch ||
              plan.profit != preview.profit ||
              plan.onTimeCount != preview.onTimeCount ||
              plan.returnMinutes.ceil() != preview.returnMinutes.ceil());
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name),
          if (hasImpact)
            Text(
              strings.garageRouteEstimate(
                preview.onTimeCount,
                preview.returnMinutes.ceil(),
                preview.profit,
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      );
    }

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      leading: SizedBox.square(
        dimension: 40.r,
        child: vehicleSprite(context, garage.active),
      ),
      title: Text(
        '${strings.garageTitle} · ${vehicleName(context, garage.active)}',
      ),
      children: [
        for (final target in FleetVehicle.values)
          Builder(
            builder: (context) {
              final cost = garage.owned.contains(target) ? 0 : target.price;
              final spec = garage.select(target).vehicle;
              return Row(
                children: [
                  SizedBox.square(
                    dimension: 44.r,
                    child: vehicleSprite(context, target),
                  ),
                  Expanded(
                    child: title(
                      '${vehicleName(context, target)} · ${strings.vehicleSpecs(spec.capacity, spec.speedKph.toStringAsFixed(1), spec.costPerKm.toStringAsFixed(1))}',
                      spec,
                    ),
                  ),
                  AppPlatformTextButton(
                    text: target == garage.active
                        ? strings.inUse
                        : cost == 0
                        ? strings.useVehicle
                        : strings.buyVehicle(cost),
                    onPressed: target == garage.active || cost > day.coins
                        ? null
                        : () => notifier.selectVehicle(target),
                  ),
                ],
              );
            },
          ),
        for (final upgrade in Upgrade.values)
          if (upgrade != Upgrade.efficiency || garage.vehicle.costPerKm > 0)
            Builder(
              builder: (context) {
                final cost = garage.price(upgrade);
                final name = switch (upgrade) {
                  Upgrade.capacity => strings.upgradeCapacity,
                  Upgrade.speed => strings.upgradeSpeed,
                  Upgrade.efficiency => strings.upgradeEfficiency,
                };
                return Row(
                  children: [
                    Expanded(
                      child: title(
                        '$name · ${garage.level(upgrade)}/3',
                        garage.upgrade(upgrade).vehicle,
                      ),
                    ),
                    AppPlatformTextButton(
                      text: cost == null
                          ? strings.maxLevel
                          : strings.buyVehicle(cost),
                      onPressed: cost == null || cost > day.coins
                          ? null
                          : () => notifier.upgrade(upgrade),
                    ),
                  ],
                );
              },
            ),
      ],
    );
  }
}
