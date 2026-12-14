import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import '../../data/model/delivery_plan.dart';
import 'delivery_map.dart';

class DeliveryOrderList extends StatelessWidget {
  const DeliveryOrderList({
    super.key,
    required this.capacity,
    required this.plan,
    required this.available,
    required this.selected,
    required this.onToggle,
    required this.onMoveEarlier,
    this.pair,
  });

  final int capacity;
  final DeliveryPlan plan;
  final List<DeliveryOrder> available;
  final List<DeliveryOrder> selected;
  final ValueChanged<DeliveryOrder> onToggle;
  final ValueChanged<DeliveryOrder> onMoveEarlier;
  final DeliveryPair? pair;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final contract = pair;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.deliveryBoard,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            SizedBox(width: 8.w),
            Flexible(
              child: Text(
                strings.deliveryCapacity(plan.load, capacity),
                textAlign: TextAlign.end,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: plan.load > capacity ? colors.error : colors.primary,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 6.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppParams.radius12.r),
          child: LinearProgressIndicator(
            value: (plan.load / capacity).clamp(0.0, 1.0),
            minHeight: 5.h,
            backgroundColor: colors.outlineVariant,
            color: plan.load > capacity ? colors.error : colors.primary,
            semanticsLabel: strings.deliveryCapacity(plan.load, capacity),
          ),
        ),
        if (contract != null) ...[
          SizedBox(height: 12.h),
          _buildPair(context, contract),
        ],
        SizedBox(height: 12.h),
        for (final order in selected) _buildOffer(context, order),
        for (final order in available)
          if (!selected.contains(order)) _buildOffer(context, order),
      ],
    );
  }

  Widget _buildPair(BuildContext context, DeliveryPair contract) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final first = available.firstWhere((order) => order.id == contract.firstId);
    final second = available.firstWhere(
      (order) => order.id == contract.secondId,
    );
    final earned = plan.pairReward > 0;
    return Container(
      padding: EdgeInsets.all(AppParams.gutter12.r),
      decoration: BoxDecoration(
        color: earned ? colors.primaryContainer : colors.secondaryContainer,
        borderRadius: BorderRadius.circular(AppParams.radius12.r),
        border: Border.all(color: colors.outline.withValues(alpha: .38)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(earned ? Icons.check_circle_outline : Icons.link, size: 22.r),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  earned
                      ? strings.deliveryPairReady(contract.reward)
                      : strings.deliveryPairGoal(contract.reward),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  strings.deliveryPairStops(
                    deliveryDestination(context, first),
                    deliveryDestination(context, second),
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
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
    final linked = order.id == pair?.firstId || order.id == pair?.secondId;
    final (kind, icon) = switch (order.type) {
      OrderType.standard => (
        strings.deliveryStandard,
        Icons.inventory_2_outlined,
      ),
      OrderType.express => (strings.deliveryExpress, Icons.bolt_outlined),
      OrderType.fragile => (strings.deliveryFragile, Icons.wine_bar_outlined),
      OrderType.oversized => (
        strings.deliveryOversized,
        Icons.local_shipping_outlined,
      ),
    };
    return Container(
      key: ValueKey(order.id),
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsetsDirectional.fromSTEB(10.w, 8.h, 4.w, 8.h),
      decoration: BoxDecoration(
        color: switch (index) {
          _ when late => colors.errorContainer,
          >= 0 => colors.primaryContainer,
          _ => colors.surface,
        },
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppParams.radius12.r),
      ),
      child: Row(
        children: [
          Container(
            constraints: BoxConstraints(minWidth: 32.r, minHeight: 32.r),
            padding: EdgeInsets.all(4.r),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: switch (index) {
                _ when late => colors.error,
                >= 0 => colors.secondaryContainer,
                _ => colors.surfaceContainer,
              },
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: index < 0
                ? Icon(icon, color: colors.primary, size: 18.r)
                : Text(
                    '${index + 1}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: late
                          ? colors.onError
                          : colors.onSecondaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  destination,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (linked)
                  Text(
                    strings.deliveryPairOrder,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                Text(
                  strings.deliveryOrderDetails(
                    kind,
                    order.size,
                    order.deadlineMinutes,
                    order.reward,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (stop != null)
                  Text(
                    late
                        ? strings.deliveryArrivesLate(
                            stop.completionMinutes.ceil(),
                          )
                        : strings.deliveryArrives(
                            stop.completionMinutes.ceil(),
                          ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: late ? colors.error : colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
          if (index > 0)
            AppPlatformIconButton(
              key: ValueKey('move-${order.id}'),
              tooltip: strings.deliveryMoveEarlier(destination),
              icon: Icons.arrow_upward,
              color: colors.primary,
              onPressed: () => onMoveEarlier(order),
            ),
          AppPlatformIconButton(
            key: ValueKey('toggle-${order.id}'),
            tooltip: index < 0
                ? strings.deliveryAddStop(destination)
                : strings.deliveryRemoveStop(destination),
            icon: index < 0
                ? Icons.add_circle_outline
                : Icons.remove_circle_outline,
            color: colors.primary,
            onPressed: () => onToggle(order),
          ),
        ],
      ),
    );
  }
}
