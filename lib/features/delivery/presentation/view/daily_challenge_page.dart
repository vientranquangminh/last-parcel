import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/app_circular_progress_indicator.dart';
import '../../../../common/widgets/app_platform_app_bar.dart';
import '../../../../common/widgets/app_platform_elevated_button.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import '../../../../common/utils/app_share.dart';
import '../../../../common/widgets/app_platform_modal_sheet.dart';
import '../../../../common/widgets/app_platform_outlined_button.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../common/widgets/app_scaffold.dart';
import '../../../../flavor_config.dart';
import '../../data/model/daily_offers.dart';
import '../../data/model/daily_share.dart';
import '../../data/notifier/daily_challenge_notifier.dart';
import '../../data/notifier/daily_reminder.dart';
import '../widget/campaign_map.dart';
import '../widget/daily_leaderboard_card.dart';
import '../widget/delivery_map.dart';
import '../widget/delivery_order_list.dart';
import '../widget/shift_result.dart';

/// The daily challenge: one shared puzzle per day with a best score and streak.
class DailyChallengePage extends ConsumerWidget {
  const DailyChallengePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = context.localization;
    final challenge = ref.watch(dailyChallengeProvider);
    return Theme(
      data: AppTheme.deliveryTheme(Theme.of(context)),
      child: Builder(
        builder: (context) {
          final colors = Theme.of(context).colorScheme;
          return AppPlatformScaffold(
            constrainBody: true,
            backgroundColor: colors.surfaceContainerHigh,
            appBar: AppPlatformAppBar(
              title: Text(
                challenge.value == null
                    ? strings.dailyTitle
                    : '${strings.dailyTitle} · ${challenge.value!.challenge.key}',
              ),
              leading: AppPlatformIconButton(
                icon: Icons.arrow_back,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => context.pop(),
              ),
              trailingActions: [
                if (challenge.value case final day?)
                  AppPlatformIconButton(
                    icon: Icons.emoji_events_rounded,
                    tooltip: strings.leaderboardTitle,
                    onPressed: () => showAppModalSheet<void>(
                      context,
                      builder: (_) => Padding(
                        padding: EdgeInsets.all(16.r),
                        child: DailyLeaderboardCard(day: day.challenge.key),
                      ),
                    ),
                  ),
              ],
            ),
            body: SafeArea(
              child: challenge.when(
                data: (day) => _buildChallenge(context, ref, day),
                error: (error, _) => Center(child: Text(strings.saveLoadError)),
                loading: () => Center(
                  child: AppCircularProgressIndicator(color: colors.primary),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Turns the daily reminder on, or explains that notifications are off.
  Future<void> _enableReminder(BuildContext context, WidgetRef ref) async {
    final strings = context.localization;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final enabled = await ref
        .read(dailyReminderProvider.notifier)
        .setEnabled(true);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(enabled ? strings.reminderOn : strings.reminderDenied),
      ),
    );
  }

  Widget _buildChallenge(
    BuildContext context,
    WidgetRef ref,
    DailyChallengeState day,
  ) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final notifier = ref.read(dailyChallengeProvider.notifier);
    final plan = day.result ?? day.preview;
    final offers = day.challenge.offers;
    final best = day.benchmark?.mostProfit.profit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
          child: Text(
            [
              strings.dailyIntro,
              if (day.best != null) strings.dailyBest(day.best!),
              if (day.streak > 0) strings.dailyStreak(day.streak),
            ].join(' · '),
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurface,
            ),
          ),
        ),
        Expanded(
          child: CampaignMap(
            district: District.industrial,
            map: DeliveryMap(
              vehicle: DailyChallengeState.vehicle,
              available: offers.orders,
              graph: day.graph,
              event: offers.event,
              orders: day.selected,
              plan: plan,
              onToggle: day.result == null ? notifier.toggle : null,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(10.r),
          child: day.result == null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DeliveryOrderList(
                      capacity: DailyChallengeState.vehicle.spec.capacity,
                      available: offers.orders,
                      selected: day.selected,
                      plan: plan,
                      pair: offers.pair,
                      onToggle: notifier.toggle,
                      onMoveEarlier: notifier.moveEarlier,
                    ),
                    SizedBox(height: 6.h),
                    Row(
                      children: [
                        Expanded(
                          child: AppPlatformElevatedButton(
                            text: strings.deliveryDispatch,
                            onPressed: plan.canDispatch
                                ? notifier.dispatch
                                : null,
                          ),
                        ),
                        if (!FlavorConfig.isProduction)
                          AppPlatformIconButton(
                            icon: Icons.lightbulb_rounded,
                            compact: true,
                            tooltip: strings.devShowAnswer,
                            onPressed: notifier.showAnswer,
                          ),
                      ],
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * .42,
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CoinCountUp(
                              coins: plan.profit,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (best != null && best > 0)
                              Text(
                                strings.dailyScore(
                                  plan.profit,
                                  (plan.profit * 100 / best).round().clamp(
                                    0,
                                    100,
                                  ),
                                ),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleSmall,
                              ),
                            if (day.benchmark case final benchmark?)
                              RouteCoachCard(
                                plan: plan,
                                benchmark: benchmark,
                                challenge: null,
                                stamps: const {},
                              ),
                            DailyLeaderboardCard(day: day.challenge.key),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 6.h),
                    if (ref.watch(dailyReminderProvider).value == false)
                      AppPlatformTextButton(
                        icon: Icons.notifications_active_rounded,
                        text: strings.reminderAsk,
                        onPressed: () => _enableReminder(context, ref),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: AppPlatformElevatedButton(
                            text: strings.dailyRetry,
                            onPressed: notifier.retry,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        AppPlatformOutlinedButton(
                          text: strings.dailyShare,
                          leadingIcon: Icons.share_rounded,
                          onPressed: () => ref.read(appShareProvider)(
                            dailyShareText(
                              strings: strings,
                              day: day.challenge.key,
                              plan: plan,
                              best: best,
                              streak: day.streak,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
