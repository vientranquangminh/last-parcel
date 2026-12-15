import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_language_picker.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/app_circular_progress_indicator.dart';
import '../../../../common/widgets/app_platform_elevated_button.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import '../../../../common/widgets/app_platform_list_tile.dart';
import '../../../../common/widgets/app_platform_outlined_button.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../common/widgets/app_scaffold.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/delivery_reward.dart';
import '../../data/model/garage.dart';
import '../../data/model/shift_challenge.dart';
import '../../data/repository/rewarded_video.dart';
import '../../data/model/daily_offers.dart';
import '../../data/model/road_graph.dart';
import '../../data/repository/local_checkpoint.dart';
import '../../data/notifier/daily_reminder.dart';
import '../../data/notifier/delivery_day_notifier.dart';
import '../../data/state/delivery_day_state.dart';
import '../widget/campaign_map.dart';
import '../widget/delivery_map.dart';
import '../widget/delivery_tutorial.dart';
import '../widget/backup_account_sheet.dart';
import '../widget/cloud_backup_panel.dart';
import '../../../../flavor_config.dart';
import '../../../../navigation/route_const.dart';
import '../../data/notifier/cosmetics.dart';
import '../../data/notifier/backup_account.dart';
import '../../data/repository/cosmetic_store.dart';
import '../../../../common/widgets/app_platform_modal_sheet.dart';
import '../../../../common/widgets/app_platform_switch.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../widget/achievement_list.dart';
import '../widget/garage_panel.dart';
import '../widget/shift_result.dart';
import '../widget/delivery_order_list.dart';
import '../widget/depot_plate.dart';
import '../widget/shift_stamp_board.dart';

class DeliveryPage extends ConsumerStatefulWidget {
  const DeliveryPage({super.key});

  @override
  ConsumerState<DeliveryPage> createState() => _DeliveryPageState();
}

class _DeliveryPageState extends ConsumerState<DeliveryPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _journey;
  late final AppLifecycleListener _lifecycle;
  bool _paused = false;
  RewardedVideo? _video;
  int _speed = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(dailyReminderProvider.notifier).refresh());
    });
    if (RewardedVideo.enabled) {
      _video = RewardedVideo();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_video!.start());
      });
    }
    _journey = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          ref.read(deliveryDayProvider.notifier).settle();
        }
      });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          ref.read(deliveryDayProvider).phase == DeliveryPhase.delivering &&
          !_journey.isAnimating) {
        _runJourney();
      }
    });
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _journey.stop();
        ref.read(gameSessionProvider).asData?.value.cloud?.foreground(false);
      },
      onResume: () {
        if (CosmeticStore.key.isNotEmpty) {
          ref.invalidate(cosmeticCatalogProvider);
        }
        ref.read(gameSessionProvider).asData?.value.cloud?.foreground(true);
        if (!_paused &&
            ref.read(deliveryDayProvider).phase == DeliveryPhase.delivering) {
          _runJourney();
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _journey.dispose();
    _video?.dispose();
    super.dispose();
  }

  void _runJourney() {
    final remainingMillis = (15000 * (1 - _journey.value) / _speed).round();
    _journey.animateTo(1, duration: Duration(milliseconds: remainingMillis));
  }

  void _dispatch(RoadGraph graph) {
    if (!ref.read(deliveryDayProvider.notifier).dispatch(graph)) return;
    _journey.reset();
    setState(() {
      _paused = false;
      _speed = 1;
    });
    _runJourney();
  }

  void _toggleSpeed() {
    setState(() => _speed = _speed == 1 ? 3 : 1);
    if (!_paused) _runJourney();
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    if (_paused) {
      _journey.stop();
    } else {
      _runJourney();
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.deliveryTheme(Theme.of(context)),
    child: Consumer(builder: (context, ref, _) => _buildSession(context, ref)),
  );

  Widget _buildSession(BuildContext context, WidgetRef ref) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final day = ref.watch(deliveryDayProvider);
    final graph = ref.watch(gameSessionProvider);
    ref.listen(deliveryDayProvider, (previous, next) {
      if (previous?.phase != DeliveryPhase.delivering &&
          next.phase == DeliveryPhase.delivering &&
          !_journey.isAnimating) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              !_journey.isAnimating &&
              ref.read(deliveryDayProvider).phase == DeliveryPhase.delivering) {
            _journey.reset();
            setState(() {
              _paused = false;
              _speed = 1;
            });
            _runJourney();
          }
        });
      }
    });
    return AppPlatformScaffold(
      constrainBody: true,
      backgroundColor: colors.surfaceContainerHigh,
      body: SafeArea(
        child: graph.when(
          skipLoadingOnRefresh: false,
          data: (session) => Column(
            children: [
              if (session.cloud case final backup?)
                if (backup.ready)
                  ListenableBuilder(
                    listenable: backup,
                    builder: (context, _) {
                      if (backup.needsChoice) {
                        return Text(strings.cloudConflict);
                      }
                      if (backup.dirty) return Text(strings.cloudPending);
                      return const SizedBox.shrink();
                    },
                  ),
              if (day.saveFailed)
                AppPlatformTextButton(
                  onPressed: ref.read(deliveryDayProvider.notifier).retrySave,
                  text: strings.saveRetry,
                ),
              if (session.store?.recovered ?? false)
                Text(strings.saveRecovered),
              Expanded(
                child:
                    session.cloud != null &&
                        (!session.cloud!.ready ||
                            session.cloud!.deletionPending())
                    ? SingleChildScrollView(
                        child: Column(
                          children: [
                            _trialsLink(context),
                            CloudBackupPanel(session.cloud!),
                          ],
                        ),
                      )
                    : _buildDay(context, day, day.roadsFor(session.graph), ref),
              ),
            ],
          ),
          error: (error, stack) => Padding(
            padding: EdgeInsets.all(20.r),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  error is UnsupportedCheckpoint
                      ? strings.saveNewer
                      : strings.saveLoadError,
                  style: theme.textTheme.titleMedium,
                ),
                SizedBox(height: 12.h),
                AppPlatformElevatedButton(
                  text: strings.deliveryRetry,
                  onPressed: () => ref.invalidate(gameSessionProvider),
                ),
                _trialsLink(context),
                AppPlatformTextButton(
                  text: strings.backupAccount,
                  onPressed: () => showAppModalSheet<void>(
                    context,
                    builder: (_) => const BackupAccountSheet(),
                  ),
                ),
              ],
            ),
          ),
          loading: () => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _trialsLink(context),
                AppCircularProgressIndicator(color: colors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _trialsLink(BuildContext context) => AppPlatformTextButton(
    key: const ValueKey('warehouse-back-to-trials'),
    icon: Icons.home_outlined,
    text: context.localization.trialBackToTrials,
    onPressed: () => context.go(AppRoutePath.trials),
  );

  Widget _buildDay(
    BuildContext context,
    DeliveryDayState day,
    RoadGraph graph,
    WidgetRef ref,
  ) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final notifier = ref.read(deliveryDayProvider.notifier);
    final cosmeticCatalog = ref.watch(cosmeticCatalogProvider).asData?.value;
    final currentUid = CosmeticStore.key.isNotEmpty
        ? ref.watch(backupUserProvider).asData?.value?.uid
        : null;
    final cosmetics = cosmeticCatalog?.uid == currentUid
        ? cosmeticCatalog?.owned ?? const <Cosmetic>{}
        : const <Cosmetic>{};
    final plan = day.dispatchedPlan ?? notifier.preview(graph);
    final helper = day.dispatchedPlan != null
        ? day.helperPlan
        : notifier.helperPreview(graph);
    final helperVehicle = day.dispatchedPlan != null
        ? (day.helperPlan == null ? null : day.rule?.vehicle)
        : day.activeRule?.vehicle;
    final challenge = notifier.challenge;
    String districtName(District district) => switch (district) {
      District.residential => strings.deliveryDistrict,
      District.commercial => strings.commercialArea,
      District.industrial => strings.industrialArea,
    };
    final focus = day.district == District.residential
        ? null
        : day.daily?.featuredDistrict;
    final nextArea = District.values.elementAtOrNull(day.district.index + 1);
    final isPlanning = day.phase == DeliveryPhase.planning;
    final isDelivering = day.phase == DeliveryPhase.delivering;
    final roadAlerts = [
      if (graph.edges.any((edge) => edge.isClosed)) strings.roadwork,
      if (graph.edges.any((edge) => edge.isRough)) strings.roughRoad,
      if (graph.edges.any((edge) => DayEvent.isJammed(edge, day.daily?.event)))
        strings.congestion,
    ];
    final map = AnimatedBuilder(
      animation: _journey,
      builder: (context, child) => CampaignMap(
        district: day.district,
        day: day.day,
        featuredDistrict: focus,
        helper: helper,
        helperVehicle: helperVehicle,
        map: DeliveryMap(
          vehicle: day.garage.active,
          cosmetics: cosmetics,
          available: day.offers,
          graph: graph,
          event: day.daily?.event,
          orders: day.selected,
          plan: plan,
          onToggle: isPlanning ? notifier.toggle : null,
          journeyProgress: isDelivering ? _journey.value : null,
        ),
      ),
    );
    final controls = DepotPlate(
      face: colors.primary,
      edge: colors.inverseSurface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isPlanning)
            Flexible(
              child: SingleChildScrollView(
                child: DeliveryOrderList(
                  capacity: day.garage.vehicle.capacity,
                  available: day.offers,
                  selected: day.selected,
                  plan: plan,
                  pair: day.daily?.pair,
                  onToggle: notifier.toggle,
                  onMoveEarlier: notifier.moveEarlier,
                  onOpenGarage: () => showAppModalSheet<void>(
                    context,
                    builder: (context) => SingleChildScrollView(
                      padding: EdgeInsets.all(16.r),
                      child: const GaragePanel(initiallyExpanded: true),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 6.h, 12.w, 10.h),
            child: switch (day.phase) {
              DeliveryPhase.planning => _buildDispatch(
                context,
                graph,
                plan,
                _autoRouteText(context, day, helper),
                day.todayStamps.contains(ShiftStamp.cleared) ||
                        challenge?.canClear != true
                    ? 0
                    : challenge!.requiredOnTime - plan.onTimeCount,
              ),
              DeliveryPhase.delivering => _buildJourney(context, plan),
              DeliveryPhase.summary => _buildSummary(
                context,
                day,
                graph,
                plan,
                notifier,
                challenge,
                helper,
              ),
            },
          ),
        ],
      ),
    );

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 0),
          child: Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: strings.trialBackToTrials,
                  child: InkWell(
                    key: const ValueKey('warehouse-back-to-trials'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => context.go(AppRoutePath.trials),
                    child: DepotPlate(
                      face: colors.inverseSurface,
                      edge: colors.primary,
                      padding: EdgeInsets.symmetric(
                        horizontal: 8.w,
                        vertical: 4.h,
                      ),
                      radius: AppParams.radius12,
                      depth: 4,
                      child: Row(
                        children: [
                          Icon(
                            Icons.home_outlined,
                            color: colors.onInverseSurface,
                            size: 18.r,
                          ),
                          SizedBox(width: 5.w),
                          Flexible(
                            child: Text(
                              strings.deliveryTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: colors.onInverseSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 5.w),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .40,
                ),
                child: DepotPlate(
                  face: colors.secondaryContainer,
                  edge: colors.inverseSurface,
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 7.h),
                  radius: AppParams.radius12,
                  depth: 4,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.toll,
                        color: colors.onSecondaryContainer,
                        size: 17.r,
                      ),
                      SizedBox(width: 3.w),
                      Flexible(
                        child: Text(
                          strings.deliveryCoins(day.coins),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onSecondaryContainer,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!isDelivering)
                AppPlatformIconButton(
                  onPressed: () => _openModes(context),
                  icon: Icons.sports_esports_rounded,
                  tooltip: strings.playModes,
                  color: colors.inverseSurface,
                ),
              if (!isDelivering)
                AppPlatformIconButton(
                  onPressed: () =>
                      _openDepotMenu(context, day, graph, nextArea),
                  icon: Icons.settings_rounded,
                  tooltip: strings.deliverySettings,
                  color: colors.inverseSurface,
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(12.w, 4.h, 12.w, 3.h),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              '${strings.gameDay(day.day)} · ${districtName(day.district)}${day.day > 30 ? ' · ${strings.endlessMode}' : ''}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        if (isPlanning && focus != null)
          Padding(
            padding: EdgeInsetsDirectional.only(start: 12.w, end: 12.w),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                strings.featuredDistrict(districtName(focus)),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.primary,
                ),
              ),
            ),
          ),
        if (isPlanning && challenge?.canClear == true)
          Padding(
            padding: EdgeInsets.fromLTRB(9.w, 2.h, 9.w, 1.h),
            child: ShiftStampBoard(day: day, challenge: challenge!, plan: plan),
          ),
        if (isPlanning && day.fresh.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 2.h, 12.w, 1.h),
            child: FreshAchievements(achievements: day.fresh),
          ),
        if (day.daily?.event case final event? when !isDelivering)
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 2.h, 12.w, 1.h),
            child: Row(
              children: [
                Icon(
                  switch (event) {
                    DayEvent.rain => Icons.water_drop_rounded,
                    DayEvent.rushHour => Icons.traffic_rounded,
                    DayEvent.marketDay => Icons.storefront_rounded,
                  },
                  size: 16.r,
                  color: colors.primary,
                ),
                SizedBox(width: 4.w),
                Expanded(
                  child: Text(
                    switch (event) {
                      DayEvent.rain => strings.eventRain,
                      DayEvent.rushHour => strings.eventRushHour,
                      DayEvent.marketDay => strings.eventMarketDay,
                    },
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (roadAlerts.isNotEmpty)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.w),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 15.r,
                  color: colors.error,
                ),
                SizedBox(width: 4.w),
                Expanded(
                  child: Text(
                    roadAlerts.join(' · '),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth > constraints.maxHeight * 1.25;
              final deck = Padding(
                padding: EdgeInsets.fromLTRB(9.w, 4.h, 9.w, 4.h),
                child: controls,
              );
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: map),
                    Expanded(child: SingleChildScrollView(child: deck)),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: map),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight * .61,
                    ),
                    child: isPlanning
                        ? deck
                        : SingleChildScrollView(child: deck),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// Shows the other ways to play: the daily challenge and rush shifts.
  void _openModes(BuildContext context) {
    showAppModalSheet<void>(
      context,
      builder: (sheetContext) {
        final strings = sheetContext.localization;
        void open(String route) {
          Navigator.of(sheetContext).pop();
          context.pushNamed<void>(route);
        }

        return SingleChildScrollView(
          padding: EdgeInsets.all(16.r),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.playModes,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              AppPlatformListTile(
                leading: const Icon(Icons.today_rounded),
                title: Text(strings.dailyPlay),
                subtitle: Text(strings.dailyIntro),
                onTap: () => open(AppRouteName.dailyChallenge),
              ),
              AppPlatformListTile(
                leading: const Icon(Icons.bolt_rounded),
                title: Text(strings.rushTitle),
                subtitle: Text(strings.rushIntro),
                onTap: () => open(AppRouteName.rush),
              ),
              AppPlatformListTile(
                leading: const Icon(Icons.grid_view_rounded),
                title: Text(strings.trialTitle),
                onTap: () => open(AppRouteName.trials),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openDepotMenu(
    BuildContext context,
    DeliveryDayState day,
    RoadGraph graph,
    District? nextArea,
  ) {
    showAppModalSheet<void>(
      context,
      builder: (sheetContext) {
        final strings = sheetContext.localization;
        return SingleChildScrollView(
          padding: EdgeInsets.all(16.r),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.deliverySettings,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              AppPlatformTextButton(
                icon: Icons.language,
                text: strings.language,
                onPressed: () => showAppLanguagePicker(sheetContext, ref),
              ),
              AppPlatformTextButton(
                icon: Icons.emoji_events_outlined,
                text: strings.achievementsTitle,
                onPressed: () => showAppModalSheet<void>(
                  sheetContext,
                  builder: (_) => const AchievementList(),
                ),
              ),
              AppPlatformTextButton(
                icon: Icons.cloud_outlined,
                text: strings.backupAccount,
                onPressed: () => showAppModalSheet<void>(
                  sheetContext,
                  builder: (_) => const BackupAccountSheet(),
                ),
              ),
              if (day.phase == DeliveryPhase.planning) ...[
                AppPlatformTextButton(
                  icon: Icons.storefront_outlined,
                  text: strings.shopTitle,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    ref.invalidate(cosmeticCatalogProvider);
                    context.pushNamed<void>(AppRouteName.cosmeticShop);
                  },
                ),
                Consumer(
                  builder: (context, ref, _) {
                    final tutorialSkipped = ref.watch(
                      deliveryDayProvider.select((day) => day.tutorialSkipped),
                    );
                    return DeliveryTutorial(
                      day: day.day,
                      skipped: tutorialSkipped,
                      onSkip: ref
                          .read(deliveryDayProvider.notifier)
                          .skipTutorial,
                    );
                  },
                ),
                if (nextArea != null)
                  Text(
                    strings.nextDistrict(
                      nextArea.firstDay,
                      day.onTime,
                      nextArea.goal,
                    ),
                  ),
                Consumer(
                  builder: (context, ref, child) => Row(
                    children: [
                      Expanded(child: Text(strings.reminderSetting)),
                      AppPlatformSwitch(
                        value: ref.watch(dailyReminderProvider).value ?? false,
                        onChanged: (enabled) async {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          final result = await ref
                              .read(dailyReminderProvider.notifier)
                              .setEnabled(enabled);
                          if (enabled && !result) {
                            messenger?.showSnackBar(
                              SnackBar(content: Text(strings.reminderDenied)),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
                if (GameDiagnostics.available)
                  ValueListenableBuilder<bool>(
                    valueListenable: GameDiagnostics.optedIn,
                    builder: (context, enabled, child) => Row(
                      children: [
                        Expanded(child: Text(strings.shareDiagnostics)),
                        AppPlatformSwitch(
                          value: enabled,
                          onChanged: GameDiagnostics.setOptIn,
                        ),
                      ],
                    ),
                  ),
                if (_video case final video?)
                  _rewardAction(video, DeliveryReward.vipContract, day, graph),
              ],
              if (_video case final video?)
                ListenableBuilder(
                  listenable: video,
                  builder: (context, _) => video.privacyRequired
                      ? AppPlatformTextButton(
                          text: strings.rewardPrivacy,
                          onPressed: video.isShowing
                              ? null
                              : video.privacyOptions,
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDispatch(
    BuildContext context,
    RoadGraph graph,
    DeliveryPlan plan,
    String? autoRoute,
    int clearanceShortfall,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = context.localization;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _planStatus(context, plan),
          style: theme.textTheme.labelLarge?.copyWith(
            color: plan.issue != null && plan.issue != PlanIssue.empty
                ? colors.errorContainer
                : colors.onPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (plan.canDispatch)
          Text(
            clearanceShortfall > 0
                ? strings.shiftShortfall(clearanceShortfall)
                : strings.deliveryOutcome(plan.onTimeCount, plan.lateCount),
            style: theme.textTheme.labelSmall?.copyWith(
              color: clearanceShortfall > 0
                  ? colors.errorContainer
                  : colors.onPrimary,
            ),
          ),
        if (autoRoute != null)
          Text(
            autoRoute,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onPrimary,
            ),
          ),
        SizedBox(height: 5.h),
        Row(
          children: [
            Expanded(
              child: _depotAction(
                context,
                icon: Icons.local_shipping_rounded,
                label: strings.deliveryDispatch,
                onPressed: plan.canDispatch ? () => _dispatch(graph) : null,
              ),
            ),
            if (!FlavorConfig.isProduction)
              AppPlatformIconButton(
                icon: Icons.lightbulb_rounded,
                compact: true,
                tooltip: strings.devShowAnswer,
                color: colors.onPrimary,
                onPressed: () =>
                    ref.read(deliveryDayProvider.notifier).showAnswer(graph),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildJourney(BuildContext context, DeliveryPlan plan) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = context.localization;
    return AnimatedBuilder(
      animation: _journey,
      builder: (context, child) {
        final elapsed = plan.returnMinutes * _journey.value;
        final next = plan.stops
            .where((stop) => stop.completionMinutes > elapsed)
            .firstOrNull;
        final completed = plan.stops
            .where((stop) => stop.completionMinutes <= elapsed)
            .length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              next == null
                  ? strings.shiftReturning
                  : strings.shiftNextStop(
                      deliveryDestination(context, next.order),
                    ),
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.onPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 6.h),
              child: LinearProgressIndicator(
                value: _journey.value,
                color: colors.secondaryContainer,
                backgroundColor: colors.inverseSurface,
                semanticsLabel: strings.deliveryInProgress,
                borderRadius: BorderRadius.circular(AppParams.radius12.r),
              ),
            ),
            Text(
              strings.shiftDeliveredProgress(completed, plan.stops.length),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onPrimary,
              ),
            ),
            child!,
          ],
        );
      },
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 4.w,
        children: [
          AppPlatformTextButton(
            onPressed: _togglePause,
            text: _paused ? strings.deliveryResume : strings.deliveryPause,
            color: colors.onPrimary,
          ),
          AppPlatformTextButton(
            onPressed: _toggleSpeed,
            text: strings.deliverySpeed(_speed),
            color: colors.onPrimary,
          ),
          AppPlatformTextButton(
            onPressed: () => _journey.value = 1,
            text: strings.deliverySkip,
            color: colors.onPrimary,
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(
    BuildContext context,
    DeliveryDayState day,
    RoadGraph graph,
    DeliveryPlan plan,
    DeliveryDayNotifier notifier,
    ShiftChallenge? challenge,
    DeliveryPlan? helper,
  ) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canAdvance = day.canAdvance(challenge);
    final attempt = challenge?.earnedBy(plan) ?? const <ShiftStamp>{};
    final benchmark = notifier.benchmark(graph, reserveHelper: false);
    final nextVehicle = FleetVehicle.values
        .where((vehicle) => !day.garage.owned.contains(vehicle))
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .34,
          ),
          child: SingleChildScrollView(
            child: DepotPlate(
              face: colors.surface,
              edge: colors.inverseSurface,
              padding: EdgeInsets.all(9.r),
              radius: AppParams.radius12,
              depth: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.deliveryComplete,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (challenge?.canClear == true)
                        ShiftResultStars(
                          earned: attempt,
                          kept: day.todayStamps.difference(attempt),
                        ),
                      CoinCountUp(
                        coins: day.shiftProfit,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  if (challenge?.canClear == true) ...[
                    Text(
                      canAdvance
                          ? strings.shiftCleared
                          : strings.shiftRetry(challenge!.requiredOnTime),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: canAdvance ? colors.primary : colors.error,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    ShiftStampBoard(
                      day: day,
                      challenge: challenge!,
                      plan: plan,
                    ),
                  ],
                  if (benchmark != null)
                    RouteCoachCard(
                      plan: plan,
                      benchmark: benchmark,
                      challenge: challenge,
                      stamps: day.todayStamps,
                      onRetryForStamps: (route) =>
                          notifier.replay(suggestion: route),
                    ),
                  Text(
                    strings.deliveryOutcome(plan.onTimeCount, plan.lateCount),
                  ),
                  Text(
                    strings.deliveryDistance(
                      (plan.distanceMeters / 1000).toStringAsFixed(1),
                    ),
                  ),
                  Text(
                    strings.deliverySummaryMoney(
                      plan.revenue,
                      plan.cost,
                      plan.profit,
                    ),
                  ),
                  if (helper != null && day.rule != null)
                    Text(
                      strings.autoRouteResult(
                        vehicleName(context, day.rule!.vehicle),
                        helper.onTimeCount,
                        helper.profit,
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  if (plan.pairReward > 0)
                    Text(
                      strings.deliveryPairEarned(plan.pairReward),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  if (day.fresh.isNotEmpty)
                    FreshAchievements(achievements: day.fresh),
                  if (nextVehicle != null)
                    Text(
                      day.coins >= nextVehicle.price
                          ? strings.shiftVehicleReady(
                              vehicleName(context, nextVehicle),
                            )
                          : strings.shiftVehicleFund(
                              vehicleName(context, nextVehicle),
                              day.coins,
                              nextVehicle.price,
                            ),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  if (_video case final video?)
                    _rewardAction(
                      video,
                      DeliveryReward.doubleProfit,
                      day,
                      graph,
                    ),
                ],
              ),
            ),
          ),
        ),
        AppPlatformTextButton(
          onPressed: notifier.replay,
          text: strings.deliveryReplay,
          color: colors.onPrimary,
        ),
        _depotAction(
          context,
          icon: Icons.arrow_forward_rounded,
          label: strings.nextDay,
          onPressed: canAdvance ? notifier.nextDay : null,
        ),
      ],
    );
  }

  Widget _depotAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    final colors = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    return DepotPlate(
      face: enabled ? colors.secondaryContainer : colors.primaryContainer,
      edge: colors.inverseSurface,
      radius: AppParams.radius12,
      depth: enabled ? 4 : 2,
      child: AppPlatformElevatedButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 20.r),
        text: label,
        color: Colors.transparent,
        textColor: colors.onSecondaryContainer,
        borderRadius: AppParams.radius12.r,
      ),
    );
  }

  Widget _rewardAction(
    RewardedVideo video,
    DeliveryReward reward,
    DeliveryDayState day,
    RoadGraph graph,
  ) {
    final notifier = ref.read(deliveryDayProvider.notifier);
    final strings = context.localization;
    if (!notifier.canEarn(reward, graph)) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: video,
      builder: (context, _) {
        final available = video.canShow(reward);
        return Column(
          children: [
            AppPlatformOutlinedButton(
              leadingIcon: Icons.play_circle_outline,
              text: reward == DeliveryReward.doubleProfit
                  ? strings.rewardDoubleProfit
                  : strings.rewardVip,
              onPressed: !available
                  ? null
                  : () => video.show(reward, () {
                      if (mounted) notifier.claimReward(reward, day, graph);
                    }),
            ),
            if (!available && !video.isShowing)
              Text(
                strings.rewardUnavailable,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        );
      },
    );
  }

  String? _autoRouteText(
    BuildContext context,
    DeliveryDayState day,
    DeliveryPlan? helper,
  ) {
    final strings = context.localization;
    final rule = day.rule;
    if (rule == null || rule.vehicle == day.garage.active) return null;
    if (rule.paused) return strings.autoRoutePaused;
    final name = vehicleName(context, rule.vehicle);
    if (helper == null) return strings.autoRouteNone(name);
    return strings.autoRoutePlan(name, helper.stops.length, helper.profit);
  }

  String _planStatus(BuildContext context, DeliveryPlan plan) {
    final strings = context.localization;
    return switch (plan.issue) {
      PlanIssue.empty => strings.deliveryChooseOrders,
      PlanIssue.overCapacity => strings.deliveryOverCapacity,
      PlanIssue.unreachable => strings.deliveryUnreachable,
      PlanIssue.overtime => strings.deliveryOvertime,
      null => strings.deliveryPreview(plan.returnMinutes.ceil(), plan.profit),
    };
  }
}
