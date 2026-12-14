import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_language.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/app_circular_progress_indicator.dart';
import '../../../../common/widgets/app_platform_elevated_button.dart';
import '../../../../common/widgets/app_platform_outlined_button.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../common/widgets/app_scaffold.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/delivery_reward.dart';
import '../../data/repository/rewarded_video.dart';
import '../../data/model/daily_offers.dart';
import '../../data/model/road_graph.dart';
import '../../data/repository/local_checkpoint.dart';
import '../../data/notifier/delivery_day_notifier.dart';
import '../../data/state/delivery_day_state.dart';
import '../widget/campaign_map.dart';
import '../widget/delivery_map.dart';
import '../widget/delivery_tutorial.dart';
import '../widget/backup_account_sheet.dart';
import '../widget/cloud_backup_panel.dart';
import '../../../../navigation/route_const.dart';
import '../../data/notifier/cosmetics.dart';
import '../../data/notifier/backup_account.dart';
import '../../data/repository/cosmetic_store.dart';
import '../../../../common/widgets/app_platform_modal_sheet.dart';
import '../../../../common/widgets/app_platform_switch.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../widget/garage_panel.dart';
import '../widget/delivery_order_list.dart';

class DeliveryPage extends ConsumerStatefulWidget {
  const DeliveryPage({super.key});

  @override
  ConsumerState<DeliveryPage> createState() => _DeliveryPageState();
}

class _DeliveryPageState extends ConsumerState<DeliveryPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _journey;
  final _dayScroll = ScrollController();
  late final AppLifecycleListener _lifecycle;
  bool _paused = false;
  RewardedVideo? _video;
  int _speed = 1;

  @override
  void initState() {
    super.initState();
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
    _dayScroll.dispose();
    _video?.dispose();
    super.dispose();
  }

  void _runJourney() {
    final remainingMillis = (15000 * (1 - _journey.value) / _speed).round();
    _journey.animateTo(1, duration: Duration(milliseconds: remainingMillis));
  }

  void _dispatch(RoadGraph graph) {
    if (!ref.read(deliveryDayProvider.notifier).dispatch(graph)) return;
    if (_dayScroll.hasClients) _dayScroll.jumpTo(0);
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

  Future<void> _chooseLanguage() async {
    final current = Localizations.localeOf(context);
    final locale = await showAppModalSheet<Locale>(
      context,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.all(16.r),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              sheetContext.localization.language,
              style: Theme.of(sheetContext).textTheme.titleLarge,
            ),
            for (final (code, name) in const [
              ('en', 'English'),
              ('vi', 'Tiếng Việt'),
              ('ar', 'العربية'),
            ])
              Semantics(
                selected: current.languageCode == code,
                child: AppPlatformTextButton(
                  text: name,
                  icon: current.languageCode == code ? Icons.check : null,
                  onPressed: () => Navigator.of(sheetContext).pop(Locale(code)),
                ),
              ),
          ],
        ),
      ),
    );
    if (mounted && locale != null && locale != current) {
      await ref.read(appLanguageProvider.notifier).select(locale);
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
      body: SafeArea(
        child: graph.when(
          skipLoadingOnRefresh: false,
          data: (session) => Column(
            children: [
              if (day.phase != DeliveryPhase.delivering)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4.w,
                  children: [
                    AppPlatformTextButton(
                      text: strings.backupAccount,
                      onPressed: () => showAppModalSheet<void>(
                        context,
                        builder: (_) => const BackupAccountSheet(),
                      ),
                    ),
                    AppPlatformTextButton(
                      text: strings.language,
                      icon: Icons.language,
                      onPressed: _chooseLanguage,
                    ),
                  ],
                ),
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
                        child: CloudBackupPanel(session.cloud!),
                      )
                    : _buildDay(
                        context,
                        day,
                        day.daily?.graph ?? session.graph,
                        ref,
                      ),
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
            child: AppCircularProgressIndicator(color: colors.primary),
          ),
        ),
      ),
    );
  }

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
    final districtName = switch (day.district) {
      District.residential => strings.deliveryDistrict,
      District.commercial => strings.commercialArea,
      District.industrial => strings.industrialArea,
    };
    final nextArea = District.values.elementAtOrNull(day.district.index + 1);
    final isPlanning = day.phase == DeliveryPhase.planning;
    final isDelivering = day.phase == DeliveryPhase.delivering;
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.deliveryTitle,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Icon(Icons.toll_outlined, color: colors.primary, size: 20.r),
              SizedBox(width: 6.w),
              Text(
                strings.deliveryCoins(day.coins),
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${strings.gameDay(day.day)} · $districtName${day.day > 30 ? ' · ${strings.endlessMode}' : ''}',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (isPlanning)
                AppPlatformTextButton(
                  text: strings.shopTitle,
                  onPressed: () {
                    ref.invalidate(cosmeticCatalogProvider);
                    context.pushNamed<void>(AppRouteName.cosmeticShop);
                  },
                ),
            ],
          ),
          SizedBox(height: 10.h),
          Expanded(
            child: SingleChildScrollView(
              controller: _dayScroll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedBuilder(
                    animation: _journey,
                    builder: (context, child) => CampaignMap(
                      district: day.district,
                      map: DeliveryMap(
                        vehicle: day.garage.active,
                        cosmetics: cosmetics,
                        available: day.offers,
                        graph: graph,
                        orders: day.selected,
                        plan: plan,
                        onToggle: isPlanning ? notifier.toggle : null,
                        journeyProgress: isDelivering ? _journey.value : null,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 12.w,
                    children: [
                      if (graph.edges.any((edge) => edge.isClosed))
                        Text(
                          strings.roadwork,
                          style: theme.textTheme.bodySmall,
                        ),
                      if (graph.edges.any((edge) => edge.isRough))
                        Text(
                          strings.roughRoad,
                          style: theme.textTheme.bodySmall,
                        ),
                      if (graph.edges.any((edge) => edge.trafficMultiplier > 1))
                        Text(
                          strings.congestion,
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  switch (day.phase) {
                    DeliveryPhase.planning => DeliveryOrderList(
                      capacity: day.garage.vehicle.capacity,
                      available: day.offers,
                      selected: day.selected,
                      plan: plan,
                      pair: day.daily?.pair,
                      onToggle: notifier.toggle,
                      onMoveEarlier: notifier.moveEarlier,
                    ),
                    DeliveryPhase.delivering => AnimatedBuilder(
                      animation: _journey,
                      builder: (context, child) {
                        final minutes = (plan.returnMinutes * _journey.value)
                            .floor();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.deliveryInProgress,
                              style: theme.textTheme.titleLarge,
                            ),
                            SizedBox(height: 8.h),
                            LinearProgressIndicator(
                              value: _journey.value,
                              semanticsLabel: strings.deliveryInProgress,
                            ),
                            SizedBox(height: 6.h),
                            Text(
                              strings.deliveryElapsed(
                                minutes,
                                plan.returnMinutes.ceil(),
                              ),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        );
                      },
                    ),
                    DeliveryPhase.summary => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.deliveryComplete,
                          style: theme.textTheme.titleLarge,
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          strings.deliveryOutcome(
                            plan.onTimeCount,
                            plan.lateCount,
                          ),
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
                        if (plan.pairReward > 0)
                          Text(
                            strings.deliveryPairEarned(plan.pairReward),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                      ],
                    ),
                  },
                  if (isPlanning) ...[
                    const GaragePanel(),
                    if (_video case final video?)
                      _rewardAction(
                        video,
                        DeliveryReward.vipContract,
                        day,
                        graph,
                      ),
                    DeliveryTutorial(
                      day: day.day,
                      skipped: day.tutorialSkipped,
                      onSkip: notifier.skipTutorial,
                    ),
                    if (nextArea != null)
                      Text(
                        strings.nextDistrict(
                          nextArea.firstDay,
                          day.onTime,
                          nextArea.goal,
                        ),
                        style: theme.textTheme.bodySmall,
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
                  ],
                  if (_video case final video? when !isDelivering)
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
            ),
          ),
          SizedBox(height: 8.h),
          if (isPlanning)
            Container(
              padding: EdgeInsets.all(AppParams.gutter12.r),
              decoration: BoxDecoration(
                color: colors.inverseSurface,
                borderRadius: BorderRadius.circular(AppParams.radius18.r),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _planStatus(context, plan),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: plan.issue != null && plan.issue != PlanIssue.empty
                          ? colors.errorContainer
                          : colors.onInverseSurface,
                    ),
                  ),
                  if (plan.canDispatch)
                    Text(
                      strings.deliveryOutcome(plan.onTimeCount, plan.lateCount),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onInverseSurface,
                      ),
                    ),
                  SizedBox(height: 8.h),
                  AppPlatformElevatedButton(
                    onPressed: plan.canDispatch ? () => _dispatch(graph) : null,
                    text: strings.deliveryDispatch,
                    icon: Icon(Icons.route_outlined, size: 19.r),
                    color: colors.secondaryContainer,
                    textColor: colors.onSecondaryContainer,
                    borderRadius: AppParams.radius12.r,
                  ),
                ],
              ),
            )
          else if (isDelivering)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6.w,
              children: [
                AppPlatformTextButton(
                  onPressed: _togglePause,
                  text: _paused
                      ? strings.deliveryResume
                      : strings.deliveryPause,
                ),
                AppPlatformTextButton(
                  onPressed: _toggleSpeed,
                  text: strings.deliverySpeed(_speed),
                ),
                AppPlatformTextButton(
                  onPressed: () => _journey.value = 1,
                  text: strings.deliverySkip,
                ),
              ],
            )
          else
            Column(
              children: [
                if (_video case final video?)
                  _rewardAction(video, DeliveryReward.doubleProfit, day, graph),
                AppPlatformTextButton(
                  onPressed: notifier.replay,
                  text: strings.deliveryReplay,
                ),
                AppPlatformElevatedButton(
                  onPressed: notifier.nextDay,
                  text: strings.nextDay,
                ),
              ],
            ),
        ],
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
