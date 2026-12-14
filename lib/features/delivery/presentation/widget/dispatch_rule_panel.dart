import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_platform_chip.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import '../../../../common/widgets/app_platform_slider.dart';
import '../../../../common/widgets/app_platform_switch.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/dispatch_rule.dart';
import '../../data/model/garage.dart';
import '../../data/notifier/delivery_day_notifier.dart';
import '../../data/state/delivery_day_state.dart';
import 'garage_panel.dart';

/// Returns the localized name of an order type.
String orderTypeName(BuildContext context, OrderType type) {
  final strings = context.localization;
  return switch (type) {
    OrderType.standard => strings.deliveryStandard,
    OrderType.express => strings.deliveryExpress,
    OrderType.fragile => strings.deliveryFragile,
    OrderType.oversized => strings.deliveryOversized,
  };
}

/// Garage controls for the rule that sends a second vehicle automatically.
class DispatchRulePanel extends ConsumerWidget {
  const DispatchRulePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(deliveryDayProvider);
    final notifier = ref.read(deliveryDayProvider.notifier);
    final strings = context.localization;
    final textTheme = Theme.of(context).textTheme;
    final planning = day.phase == DeliveryPhase.planning;
    final helpers = FleetVehicle.values
        .where(
          (vehicle) =>
              day.garage.owned.contains(vehicle) &&
              vehicle != day.garage.active,
        )
        .toList();
    final rule = day.rule;
    void save(DispatchRule next) => planning ? notifier.setRule(next) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 12.h, bottom: 4.h),
          child: Row(
            children: [
              Expanded(
                child: Text(strings.autoRuleTitle, style: textTheme.titleSmall),
              ),
              if (rule != null) ...[
                Text(strings.autoRuleActive, style: textTheme.labelMedium),
                AppPlatformSwitch(
                  value: !rule.paused,
                  onChanged: planning
                      ? (on) => save(rule.copyWith(paused: !on))
                      : null,
                ),
              ],
            ],
          ),
        ),
        if (rule == null)
          helpers.isEmpty
              ? Text(strings.autoRuleNeedsVehicle, style: textTheme.bodySmall)
              : AppPlatformTextButton(
                  text: strings.autoRuleCreate,
                  onPressed: planning
                      ? () => save(DispatchRule(vehicle: helpers.first))
                      : null,
                )
        else ...[
          Wrap(
            spacing: 6.w,
            runSpacing: 4.h,
            children: [
              for (final vehicle in FleetVehicle.values)
                if (day.garage.owned.contains(vehicle))
                  AppPlatformChip(
                    label: vehicleName(context, vehicle),
                    selected: rule.vehicle == vehicle,
                    onTap: planning
                        ? () => save(rule.copyWith(vehicle: vehicle))
                        : null,
                  ),
            ],
          ),
          if (rule.vehicle == day.garage.active)
            Text(strings.autoRuleDriving, style: textTheme.bodySmall),
          SizedBox(height: 6.h),
          Wrap(
            spacing: 6.w,
            runSpacing: 4.h,
            children: [
              AppPlatformChip(
                label: strings.autoRuleAnyType,
                selected: rule.orderType == null,
                onTap: planning
                    ? () => save(rule.copyWith(anyType: true))
                    : null,
              ),
              for (final type in OrderType.values)
                AppPlatformChip(
                  label: orderTypeName(context, type),
                  selected: rule.orderType == type,
                  onTap: planning
                      ? () => save(rule.copyWith(orderType: type))
                      : null,
                ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Text(strings.autoRuleCargo(rule.cargoLimit))),
              AppPlatformIconButton(
                icon: Icons.remove_circle_outline,
                tooltip: strings.decrease,
                onPressed: planning && rule.cargoLimit > 1
                    ? () => save(rule.copyWith(cargoLimit: rule.cargoLimit - 1))
                    : null,
              ),
              AppPlatformIconButton(
                icon: Icons.add_circle_outline,
                tooltip: strings.increase,
                onPressed: planning && rule.cargoLimit < DispatchRule.maxCargo
                    ? () => save(rule.copyWith(cargoLimit: rule.cargoLimit + 1))
                    : null,
              ),
            ],
          ),
          Text(strings.autoRuleReturn(rule.returnBy)),
          AppPlatformSlider(
            value: rule.returnBy.toDouble(),
            min: DispatchRule.minReturn.toDouble(),
            max: DispatchRule.maxReturn.toDouble(),
            divisions: (DispatchRule.maxReturn - DispatchRule.minReturn) ~/ 15,
            onChanged: planning
                ? (value) => save(rule.copyWith(returnBy: value.round()))
                : null,
          ),
          AppPlatformTextButton(
            text: strings.autoRuleRemove,
            onPressed: planning ? () => notifier.setRule(null) : null,
          ),
        ],
      ],
    );
  }
}
