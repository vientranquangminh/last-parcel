import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../data/model/delivery_plan.dart';

import 'delivery_map.dart';

class DeliveryOrderList extends StatelessWidget {
  const DeliveryOrderList({
    super.key,
    required this.selected,
    required this.capacity,
    required this.plan,
    required this.available,
    required this.onToggle,
    required this.onMoveEarlier,
  });

  final List<DeliveryOrder> selected;
  final DeliveryPlan plan;
  final int capacity;
  final List<DeliveryOrder> available;
  final ValueChanged<DeliveryOrder> onToggle;
  final ValueChanged<DeliveryOrder> onMoveEarlier;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final offers = [
      ...selected,
      ...available.where((order) => !selected.contains(order)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.deliveryOrders,
                style: theme.textTheme.titleLarge,
              ),
            ),
            Icon(Icons.inventory_2_outlined, size: 18.r, color: colors.primary),
            SizedBox(width: 6.w),
            Text(
              strings.deliveryCapacity(plan.load, capacity),
              style: theme.textTheme.labelLarge,
            ),
          ],
        ),
        SizedBox(height: 6.h),
        for (final order in offers) _buildOffer(context, order),
      ],
    );
  }

  Widget _buildOffer(BuildContext context, DeliveryOrder order) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final index = selected.indexOf(order);
    final stop = plan.stops.where((entry) => entry.order == order).firstOrNull;
    final destination = deliveryDestination(context, order);
    final kind = switch (order.type) {
      OrderType.standard => strings.deliveryStandard,
      OrderType.express => strings.deliveryExpress,
      OrderType.fragile => strings.deliveryFragile,
      OrderType.oversized => strings.deliveryOversized,
    };
    return Container(
      margin: EdgeInsets.only(bottom: 6.h),
      padding: EdgeInsets.fromLTRB(12.w, 6.h, 4.w, 6.h),
      decoration: BoxDecoration(
        color: index >= 0 ? colors.primaryContainer : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  index < 0
                      ? destination
                      : strings.deliveryStopName(index + 1, destination),
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  strings.deliveryOrderDetails(
                    kind,
                    order.size,
                    order.deadlineMinutes,
                    order.reward,
                  ),
                  style: theme.textTheme.bodySmall,
                ),
                if (order.serviceMinutes > 2)
                  Text(
                    strings.orderHandlingTime(order.serviceMinutes),
                    style: theme.textTheme.bodySmall,
                  ),
                if (stop != null)
                  Text(
                    stop.isOnTime
                        ? strings.deliveryArrives(stop.completionMinutes.ceil())
                        : strings.deliveryArrivesLate(
                            stop.completionMinutes.ceil(),
                          ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: stop.isOnTime
                          ? colors.onPrimaryContainer
                          : colors.error,
                    ),
                  ),
              ],
            ),
          ),
          if (index > 0)
            Tooltip(
              message: strings.deliveryMoveEarlier(destination),
              child: AppPlatformTextButton(
                key: ValueKey('move-${order.id}'),
                text: strings.deliveryEarlier,
                onPressed: () => onMoveEarlier(order),
              ),
            ),
          AppPlatformTextButton(
            key: ValueKey('toggle-${order.id}'),
            text: index < 0 ? strings.deliveryAdd : strings.deliveryRemove,
            onPressed: () => onToggle(order),
          ),
        ],
      ),
    );
  }
}
