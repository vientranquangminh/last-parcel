import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/widgets/app_platform_modal_sheet.dart';
import '../../../../common/widgets/app_tap_target.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/shift_challenge.dart';
import '../../data/state/delivery_day_state.dart';
import 'depot_plate.dart';

/// Describes the condition for a campaign stamp.
String shiftStampGoal(
  BuildContext context,
  ShiftChallenge challenge,
  ShiftStamp stamp,
) {
  final strings = context.localization;
  final minutes = challenge.sprintMinutes;
  return switch (stamp) {
    ShiftStamp.cleared => strings.shiftClearGoal(challenge.requiredOnTime),
    ShiftStamp.cargo =>
      challenge.usePair
          ? strings.shiftPairGoal
          : strings.shiftCargoGoal(challenge.cargoUnits),
    ShiftStamp.sprint when minutes == null => strings.coachNoStampRoute,
    ShiftStamp.sprint when challenge.expressSprint => strings.shiftExpressGoal(
      minutes!,
    ),
    ShiftStamp.sprint when challenge.soloSprint => strings.shiftSoloGoal(
      minutes!,
    ),
    ShiftStamp.sprint => strings.shiftSprintGoal(
      challenge.sprintStops,
      minutes!,
    ),
  };
}

class ShiftStampBoard extends StatelessWidget {
  const ShiftStampBoard({
    super.key,
    required this.day,
    required this.challenge,
    required this.plan,
  });

  final DeliveryDayState day;
  final ShiftChallenge challenge;
  final DeliveryPlan plan;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final earned = day.todayStamps;
    final projected = challenge.earnedBy(plan);
    final minutes = challenge.sprintMinutes!;
    return Semantics(
      button: true,
      label: strings.shiftStampCount(earned.length),
      child: AppTapTarget(
        onTap: () => showAppModalSheet<void>(
          context,
          builder: (context) => _buildDetails(context),
        ),
        builder: (context, focused, hovered) => DepotPlate(
          face: colors.surface,
          edge: focused || hovered ? colors.primary : colors.outlineVariant,
          depth: 2,
          radius: AppParams.radius12,
          padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 5.h),
          child: Row(
            children: [
              for (final (stamp, label) in [
                (
                  ShiftStamp.cleared,
                  strings.shiftClearStamp(challenge.requiredOnTime),
                ),
                (ShiftStamp.cargo, strings.shiftCargoStamp),
                (
                  ShiftStamp.sprint,
                  challenge.soloSprint
                      ? strings.shiftSoloTime(minutes)
                      : strings.shiftSprintTime(minutes),
                ),
              ])
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        earned.contains(stamp)
                            ? Icons.stars
                            : projected.contains(stamp)
                            ? Icons.check_circle_outline
                            : Icons.star_border_rounded,
                        size: 17.r,
                        color:
                            earned.contains(stamp) || projected.contains(stamp)
                            ? colors.primary
                            : colors.outline,
                      ),
                      SizedBox(width: 3.w),
                      Flexible(
                        child: Text(
                          label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Icon(Icons.info_outline, size: 15.r, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetails(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final earned = day.todayStamps;
    final projected = challenge.earnedBy(plan);
    return SingleChildScrollView(
      padding: EdgeInsets.all(16.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.shiftStampCount(earned.length),
            style: theme.textTheme.titleLarge,
          ),
          if (day.day <= 30)
            Text(
              strings.shiftCampaignCount(day.campaignStamps),
              style: theme.textTheme.bodySmall,
            ),
          for (final stamp in ShiftStamp.values)
            Padding(
              padding: EdgeInsets.only(top: 10.h),
              child: Row(
                children: [
                  Icon(
                    earned.contains(stamp)
                        ? Icons.stars
                        : projected.contains(stamp)
                        ? Icons.check_circle_outline
                        : Icons.star_border_rounded,
                    size: 20.r,
                    color: theme.colorScheme.primary,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(shiftStampGoal(context, challenge, stamp)),
                  ),
                ],
              ),
            ),
          SizedBox(height: 12.h),
          Text(strings.shiftStampRule, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
