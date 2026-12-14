import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import '../../../../common/widgets/app_tap_target.dart';
import '../../../../gen/assets.gen.dart';
import '../../data/model/delivery_plan.dart';
import 'delivery_map.dart';
import 'depot_plate.dart';

class DeliveryOrderList extends StatelessWidget {
  const DeliveryOrderList({
    super.key,
    required this.capacity,
    required this.plan,
    required this.available,
    required this.selected,
    required this.onToggle,
    required this.onMoveEarlier,
    this.onOpenGarage,
    this.pair,
  });

  final int capacity;
  final DeliveryPlan plan;
  final List<DeliveryOrder> available;
  final List<DeliveryOrder> selected;
  final ValueChanged<DeliveryOrder> onToggle;
  final ValueChanged<DeliveryOrder> onMoveEarlier;
  final VoidCallback? onOpenGarage;
  final DeliveryPair? pair;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final contract = pair;
    final remaining = available.where((order) => !selected.contains(order));
    final orderHeight =
        147.r +
        (MediaQuery.textScalerOf(context).scale(13.sp) - 13.sp).clamp(0, 16.r) *
            3;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(start: 14.w, end: 8.w),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  strings.deliveryBoard,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colors.onInverseSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Icon(
                      Icons.inventory_2,
                      size: 16.r,
                      color: colors.secondaryContainer,
                    ),
                    SizedBox(width: 5.w),
                    Flexible(
                      child: Text(
                        strings.deliveryCapacity(plan.load, capacity),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: plan.load > capacity
                              ? colors.errorContainer
                              : colors.onInverseSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onOpenGarage != null)
                AppPlatformIconButton(
                  onPressed: onOpenGarage,
                  icon: Icons.build_circle_outlined,
                  color: colors.onInverseSurface,
                  tooltip: strings.garageTitle,
                ),
            ],
          ),
        ),
        if (contract != null) _buildPair(context, contract),
        SizedBox(
          height: orderHeight,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 12.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final order in selected) _buildOffer(context, order),
                for (final order in remaining.where(_isLinked))
                  _buildOffer(context, order),
                for (final order in remaining.where(
                  (order) => !_isLinked(order),
                ))
                  _buildOffer(context, order),
              ],
            ),
          ),
        ),
      ],
    );
  }

  bool _isLinked(DeliveryOrder order) =>
      order.id == pair?.firstId || order.id == pair?.secondId;

  Widget _buildPair(BuildContext context, DeliveryPair contract) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final first = available.firstWhere((order) => order.id == contract.firstId);
    final second = available.firstWhere(
      (order) => order.id == contract.secondId,
    );
    final earned = plan.pairReward > 0;
    final description = strings.deliveryPairStops(
      deliveryDestination(context, first),
      deliveryDestination(context, second),
    );
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(12.w, 0, 12.w, 7.h),
      child: Tooltip(
        message: description,
        triggerMode: TooltipTriggerMode.tap,
        child: DepotPlate(
          depth: 2,
          radius: AppParams.radius12,
          face: earned ? colors.primaryContainer : colors.secondaryContainer,
          edge: colors.inverseSurface,
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
          child: Row(
            children: [
              Icon(
                earned ? Icons.check_circle_outline : Icons.link,
                size: 19.r,
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  earned
                      ? strings.deliveryPairReady(contract.reward)
                      : strings.deliveryPairGoal(contract.reward),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOffer(BuildContext context, DeliveryOrder order) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final index = selected.indexOf(order);
    final stop = plan.stops.where((entry) => entry.order == order).firstOrNull;
    final late = stop?.isOnTime == false;
    final destination = deliveryDestination(context, order);
    final linked = _isLinked(order);
    final (kind, icon) = switch (order.type) {
      OrderType.standard => (
        strings.deliveryStandard,
        Icons.inventory_2_outlined,
      ),
      OrderType.express => (strings.deliveryExpress, Icons.bolt),
      OrderType.fragile => (strings.deliveryFragile, Icons.wine_bar_outlined),
      OrderType.oversized => (
        strings.deliveryOversized,
        Icons.local_shipping_outlined,
      ),
    };
    final details = strings.deliveryOrderDetails(
      kind,
      order.size,
      order.deadlineMinutes,
      order.reward,
    );
    final art = switch (order.type) {
      OrderType.standard => Assets.delivery.dispatchParcel,
      OrderType.express => Assets.delivery.dispatchParcelExpress,
      OrderType.fragile => Assets.delivery.dispatchParcelFragile,
      OrderType.oversized => Assets.delivery.dispatchParcelOversized,
    };
    final toggleLabel = index < 0
        ? strings.deliveryAddStop(destination)
        : strings.deliveryRemoveStop(destination);
    final arrival = stop == null
        ? null
        : late
        ? strings.deliveryArrivesLate(stop.completionMinutes.ceil())
        : strings.deliveryArrives(stop.completionMinutes.ceil());
    return Padding(
      key: ValueKey(order.id),
      padding: EdgeInsetsDirectional.only(end: 8.w),
      child: SizedBox(
        width: 132.r,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              excludeSemantics: true,
              selected: index >= 0,
              onTap: () => onToggle(order),
              label: toggleLabel,
              value: arrival,
              hint: linked
                  ? '$details · ${strings.deliveryPairOrder}'
                  : details,
              child: Tooltip(
                message: details,
                child: AppTapTarget(
                  key: ValueKey('toggle-${order.id}'),
                  onTap: () => onToggle(order),
                  builder: (context, focused, hovered) => DepotPlate(
                    radius: AppParams.radius12,
                    depth: index >= 0 ? 3 : 5,
                    face: late
                        ? colors.errorContainer
                        : index >= 0
                        ? colors.primaryContainer
                        : colors.surfaceContainer,
                    edge: late
                        ? colors.error
                        : index >= 0 || focused || hovered
                        ? colors.primary
                        : colors.outlineVariant,
                    child: Column(
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            alignment: Alignment.center,
                            children: [
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 27.r,
                                  vertical: 3.r,
                                ),
                                child: art.image(
                                  fit: BoxFit.contain,
                                  excludeFromSemantics: true,
                                ),
                              ),
                              PositionedDirectional(
                                start: 5.r,
                                top: 5.r,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: late
                                        ? colors.error
                                        : index >= 0
                                        ? colors.secondaryContainer
                                        : colors.surface,
                                    border: Border.all(
                                      color: colors.inverseSurface,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: SizedBox.square(
                                    dimension: 26.r,
                                    child: Center(
                                      child: index < 0
                                          ? Icon(icon, size: 15.r)
                                          : Text(
                                              '${index + 1}',
                                              style: theme.textTheme.labelLarge
                                                  ?.copyWith(
                                                    color: late
                                                        ? colors.onError
                                                        : colors.onSurface,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                              if (linked)
                                PositionedDirectional(
                                  start: 10.r,
                                  bottom: 3.r,
                                  child: Icon(Icons.link, size: 17.r),
                                ),
                              PositionedDirectional(
                                end: 5.r,
                                bottom: 3.r,
                                child: Icon(
                                  index < 0
                                      ? Icons.add_circle
                                      : Icons.remove_circle,
                                  size: 21.r,
                                  color: colors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          margin: EdgeInsets.fromLTRB(3.r, 0, 3.r, 3.r),
                          padding: EdgeInsets.symmetric(
                            horizontal: 5.r,
                            vertical: 3.r,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Column(
                            children: [
                              Text(
                                destination,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _stat(
                                      context,
                                      Icons.inventory_2_outlined,
                                      order.size.toString(),
                                    ),
                                    SizedBox(width: 7.r),
                                    _stat(
                                      context,
                                      Icons.timer_outlined,
                                      strings.deliveryParcelMinutes(
                                        order.deadlineMinutes,
                                      ),
                                    ),
                                    SizedBox(width: 7.r),
                                    _stat(
                                      context,
                                      Icons.toll,
                                      order.reward.toString(),
                                    ),
                                  ],
                                ),
                              ),
                              if (arrival != null)
                                Text(
                                  arrival,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: late ? colors.error : colors.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (index > 0)
              PositionedDirectional(
                top: 0,
                end: 0,
                child: AppPlatformIconButton(
                  key: ValueKey('move-${order.id}'),
                  tooltip: strings.deliveryMoveEarlier(destination),
                  icon: Icons.arrow_upward_rounded,
                  color: colors.primary,
                  size: 20,
                  onPressed: () => onMoveEarlier(order),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, IconData icon, String value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 11.r),
      SizedBox(width: 2.r),
      Text(value, style: Theme.of(context).textTheme.labelSmall),
    ],
  );
}
