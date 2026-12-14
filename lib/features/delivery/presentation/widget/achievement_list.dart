import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_platform_list_tile.dart';
import '../../data/model/achievement.dart';
import '../../data/notifier/delivery_day_notifier.dart';

/// Returns the localized name and goal of [achievement].
(String, String) achievementText(
  BuildContext context,
  Achievement achievement,
) {
  final strings = context.localization;
  return switch (achievement) {
    Achievement.firstClear => (
      strings.achievementFirstClear,
      strings.achievementFirstClearGoal,
    ),
    Achievement.fullStamps => (
      strings.achievementFullStamps,
      strings.achievementFullStampsGoal,
    ),
    Achievement.perfectRoute => (
      strings.achievementPerfectRoute,
      strings.achievementPerfectRouteGoal,
    ),
    Achievement.rainRunner => (
      strings.achievementRainRunner,
      strings.achievementRainRunnerGoal,
    ),
    Achievement.rushHourExpress => (
      strings.achievementRushHourExpress,
      strings.achievementRushHourExpressGoal,
    ),
    Achievement.greenwayBuilt => (
      strings.achievementGreenwayBuilt,
      strings.achievementGreenwayBuiltGoal,
    ),
    Achievement.fleetRoute => (
      strings.achievementFleetRoute,
      strings.achievementFleetRouteGoal,
    ),
    Achievement.commercialOpen => (
      strings.achievementCommercialOpen,
      strings.achievementCommercialOpenGoal,
    ),
    Achievement.industrialOpen => (
      strings.achievementIndustrialOpen,
      strings.achievementIndustrialOpenGoal,
    ),
    Achievement.campaignDay30 => (
      strings.achievementCampaignDay30,
      strings.achievementCampaignDay30Goal,
    ),
  };
}

/// Returns the icon of [achievement].
IconData achievementIcon(Achievement achievement) => switch (achievement) {
  Achievement.firstClear => Icons.flag_rounded,
  Achievement.fullStamps => Icons.stars_rounded,
  Achievement.perfectRoute => Icons.route_rounded,
  Achievement.rainRunner => Icons.water_drop_rounded,
  Achievement.rushHourExpress => Icons.bolt_rounded,
  Achievement.greenwayBuilt => Icons.park_rounded,
  Achievement.fleetRoute => Icons.local_shipping_rounded,
  Achievement.commercialOpen => Icons.storefront_rounded,
  Achievement.industrialOpen => Icons.factory_rounded,
  Achievement.campaignDay30 => Icons.emoji_events_rounded,
};

/// Lines announcing achievements unlocked by the last action.
class FreshAchievements extends StatelessWidget {
  const FreshAchievements({super.key, required this.achievements});

  final List<Achievement> achievements;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          Icons.emoji_events_rounded,
          size: 18.r,
          color: theme.colorScheme.secondary,
        ),
        SizedBox(width: 4.w),
        Expanded(
          child: Text(
            strings.achievementUnlocked(
              achievements
                  .map((item) => achievementText(context, item).$1)
                  .join(', '),
              achievements.fold(0, (total, item) => total + item.reward),
            ),
            style: theme.textTheme.titleSmall,
          ),
        ),
      ],
    );
  }
}

/// Every achievement with its goal, reward and whether it is unlocked.
class AchievementList extends ConsumerWidget {
  const AchievementList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(
      deliveryDayProvider.select((day) => day.achievements),
    );
    final strings = context.localization;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.all(16.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.achievementsTitle, style: theme.textTheme.titleLarge),
          Text(
            strings.achievementsCount(
              unlocked.length,
              Achievement.values.length,
            ),
            style: theme.textTheme.bodySmall,
          ),
          for (final achievement in Achievement.values)
            Builder(
              builder: (context) {
                final (name, goal) = achievementText(context, achievement);
                final done = unlocked.contains(achievement);
                return AppPlatformListTile(
                  leading: Icon(
                    done ? achievementIcon(achievement) : Icons.lock_outline,
                    color: done
                        ? theme.colorScheme.secondary
                        : theme.colorScheme.outline,
                  ),
                  title: Text(name),
                  subtitle: Text(goal),
                  trailing: Text(strings.achievementReward(achievement.reward)),
                );
              },
            ),
        ],
      ),
    );
  }
}
