import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/app_circular_progress_indicator.dart';
import '../../../../common/widgets/app_platform_app_bar.dart';
import '../../../../common/widgets/app_platform_card.dart';
import '../../../../common/widgets/app_platform_elevated_button.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import '../../../../common/widgets/app_platform_outlined_button.dart';
import '../../../../common/widgets/app_scaffold.dart';
import '../../data/model/daily_offers.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/rush_shift.dart';
import '../../data/notifier/rush_notifier.dart';
import '../widget/campaign_map.dart';
import '../widget/delivery_map.dart';

/// Real-time rush shifts: orders keep arriving while the courier drives.
class RushPage extends ConsumerStatefulWidget {
  const RushPage({super.key});

  @override
  ConsumerState<RushPage> createState() => _RushPageState();
}

class _RushPageState extends ConsumerState<RushPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  static const _reactionMinutes = 4.0;
  static const _maxStep = .1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    ref.listenManual(rushProvider, (_, next) => _syncClock(next.value));
  }

  /// Runs the clock only while a shift is being played.
  void _syncClock(RushState? state) {
    final shift = state?.shift;
    final running = shift != null && !shift.isOver && !state!.paused;
    if (running == _ticker.isActive) return;
    if (running) {
      _last = Duration.zero;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  /// Runs the shift by the real time since the last frame.
  void _onTick(Duration elapsed) {
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (seconds <= 0) return;
    unawaited(ref.read(rushProvider.notifier).tick(seconds.clamp(0, _maxStep)));
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final rush = ref.watch(rushProvider);
    final notifier = ref.read(rushProvider.notifier);
    final shift = rush.value?.shift;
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
                shift == null
                    ? strings.rushTitle
                    : '${strings.rushLevel(RushLevel.tour.indexOf(shift.level) + 1)}'
                          ' · ${rushMapName(context, shift.level.map)}',
              ),
              leading: AppPlatformIconButton(
                icon: Icons.arrow_back,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: shift == null ? () => context.pop() : notifier.leave,
              ),
              trailingActions: [
                if (shift != null && !shift.isOver)
                  AppPlatformIconButton(
                    key: const ValueKey('rush-pause'),
                    icon: rush.value!.paused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    tooltip: rush.value!.paused
                        ? strings.rushResume
                        : strings.rushPause,
                    onPressed: notifier.togglePause,
                  ),
              ],
            ),
            body: SafeArea(
              child: rush.when(
                data: (state) => state.shift == null
                    ? _buildLevels(context, state)
                    : _buildShift(context, state, state.shift!),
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

  Widget _buildLevels(BuildContext context, RushState state) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final notifier = ref.read(rushProvider.notifier);
    return ListView(
      padding: EdgeInsets.all(12.r),
      children: [
        Text(
          strings.rushIntro,
          style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurface),
        ),
        SizedBox(height: 6.h),
        Text(strings.rushFirstSteps, style: theme.textTheme.bodySmall),
        SizedBox(height: 12.h),
        for (final (index, level) in RushLevel.tour.indexed) ...[
          AppPlatformCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings.rushLevel(index + 1),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    RushStars(stars: state.starsOf(level)),
                  ],
                ),
                Text(
                  [
                    rushMapName(context, level.map),
                    strings.rushLevelInfo(
                      level.shiftMinutes.round(),
                      level.roadblocks,
                    ),
                    if (state.best[level.id] case final best?)
                      strings.rushBest(best),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: 8.h),
                if (state.isOpen(level))
                  AppPlatformElevatedButton(
                    key: ValueKey('rush-start-${level.id}'),
                    text: strings.rushPlay,
                    onPressed: () => notifier.start(level),
                  )
                else
                  Text(
                    strings.rushLocked,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
        ],
      ],
    );
  }

  Widget _buildShift(BuildContext context, RushState state, RushShift shift) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final notifier = ref.read(rushProvider.notifier);
    final recent = [
      for (final delivery in shift.delivered)
        if (shift.now - delivery.at < _reactionMinutes)
          (
            id: delivery.parcel.order.id,
            nodeId: delivery.parcel.order.destinationNodeId,
            at: delivery.at,
            mood: delivery.stop.mood,
            earned: delivery.stop.earned,
          ),
    ];
    final offers = {for (final offer in shift.offers) offer.order.id};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
          child: Row(
            children: [
              Icon(Icons.timer_outlined, size: 18.r, color: colors.onSurface),
              SizedBox(width: 4.w),
              Expanded(
                child: Text(
                  strings.rushTimeLeft(shift.minutesLeft.ceil()),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
              Text(
                strings.deliveryCoins(shift.score),
                key: const ValueKey('rush-score'),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        if (shift.activeRoadblocks.isNotEmpty && !shift.isOver)
          ColoredBox(
            color: colors.errorContainer,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
              child: Text(
                strings.rushRoadClosed,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
          ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              CampaignMap(
                district: District.industrial,
                map: DeliveryMap(
                  vehicle: RushState.vehicle,
                  graph: shift.graph,
                  orders: [for (final parcel in shift.loaded) parcel.order],
                  available: [
                    for (final parcel in [
                      ...shift.offers,
                      ...shift.waiting,
                      ...shift.loaded,
                    ])
                      parcel.order,
                  ],
                  plan: DeliveryPlan(
                    returnMinutes: shift.level.shiftMinutes,
                    segments: shift.isOver ? const [] : shift.route,
                  ),
                  journeyProgress: shift.now / shift.level.shiftMinutes,
                  reactions: recent,
                  parkedNodeId: shift.node,
                  onToggle: shift.isOver
                      ? null
                      : (order) => notifier.command(
                          (current) => offers.contains(order.id)
                              ? current.accept(order.id)
                              : current.prioritize(order.id),
                        ),
                ),
              ),
              if (state.paused)
                ColoredBox(
                  color: colors.scrim.withValues(alpha: .4),
                  child: Center(
                    child: Text(
                      strings.rushPaused,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: colors.surface,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .42,
          ),
          child: Padding(
            padding: EdgeInsets.all(10.r),
            child: shift.isOver
                ? _buildResult(context, state, shift)
                : _buildControls(context, shift),
          ),
        ),
      ],
    );
  }

  Widget _buildControls(BuildContext context, RushShift shift) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final notifier = ref.read(rushProvider.notifier);
    final label = theme.textTheme.labelLarge?.copyWith(color: colors.onSurface);
    final detail = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(strings.rushOffers, style: label),
                if (shift.offers.isEmpty)
                  Text(strings.rushNoOffers, style: detail),
                for (final offer in shift.offers)
                  Padding(
                    padding: EdgeInsets.only(top: 4.h),
                    child: Row(
                      children: [
                        Icon(
                          offer.order.type == OrderType.express
                              ? Icons.bolt_rounded
                              : Icons.inventory_2_outlined,
                          size: 20.r,
                          color: offer.order.type == OrderType.express
                              ? colors.error
                              : colors.onSurface,
                        ),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.rushOffer(
                                  deliveryDestination(context, offer.order),
                                  offer.order.reward,
                                  offer.order.deadlineMinutes,
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.onSurface,
                                ),
                              ),
                              Text(
                                strings.rushOfferGone(
                                  (offer.expiresAt - shift.now).ceil(),
                                ),
                                style: detail,
                              ),
                            ],
                          ),
                        ),
                        AppPlatformOutlinedButton(
                          key: ValueKey('rush-accept-${offer.order.id}'),
                          text: strings.rushAccept,
                          onPressed: () => notifier.command(
                            (current) => current.accept(offer.order.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(height: 8.h),
                Text(
                  [
                    strings.rushOnBoard,
                    if (shift.waiting.isNotEmpty)
                      strings.rushWaiting(shift.waiting.length),
                  ].join(' · '),
                  style: label,
                ),
                for (final (index, parcel) in shift.loaded.indexed)
                  _buildParcel(context, shift, parcel, first: index == 0),
              ],
            ),
          ),
        ),
        SizedBox(height: 6.h),
        Row(
          children: [
            Expanded(
              child: AppPlatformElevatedButton(
                key: const ValueKey('rush-go'),
                text: strings.rushGo,
                onPressed: shift.canDispatch
                    ? () => notifier.command((current) => current.dispatch())
                    : null,
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: AppPlatformOutlinedButton(
                key: const ValueKey('rush-return'),
                text: strings.rushReturn,
                onPressed: shift.isParked || shift.returning
                    ? null
                    : () => notifier.command(
                        (current) => current.returnToDepot(),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildParcel(
    BuildContext context,
    RushShift shift,
    RushParcel parcel, {
    required bool first,
  }) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final destination = deliveryDestination(context, parcel.order);
    final left = (parcel.dueAt - shift.now).ceil();
    return Padding(
      padding: EdgeInsets.only(top: 4.h),
      child: AppPlatformCard(
        key: ValueKey('rush-next-${parcel.order.id}'),
        padding: AppParams.gutter12,
        borderColor: first ? colors.primary : null,
        onTap: () => ref
            .read(rushProvider.notifier)
            .command((current) => current.prioritize(parcel.order.id)),
        child: Semantics(
          button: true,
          label: strings.rushGoFirst(destination),
          child: Row(
            children: [
              Icon(
                first ? Icons.navigation_rounded : Icons.inventory_2_outlined,
                size: 20.r,
                color: first ? colors.primary : colors.onSurface,
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  left < 0
                      ? strings.rushOverdue(destination)
                      : strings.rushDue(destination, left),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: left < 0 ? colors.error : colors.onSurface,
                  ),
                ),
              ),
              if (first)
                Text(
                  strings.rushNext,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResult(BuildContext context, RushState state, RushShift shift) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final notifier = ref.read(rushProvider.notifier);
    final late = shift.delivered
        .where((delivery) => !delivery.stop.isOnTime)
        .length;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.rushOver,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
              RushStars(stars: shift.stars, size: 28),
            ],
          ),
          Text(
            strings.deliveryCoins(shift.score),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (state.improved)
            Text(
              strings.rushNewBest,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.tertiary,
              ),
            ),
          Text(
            strings.rushSummary(shift.delivered.length, late, shift.missed),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
            ),
          ),
          if (shift.undelivered.isNotEmpty)
            Text(
              strings.rushOwed(
                shift.undelivered.length,
                shift.unfinishedPenalty,
              ),
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
            ),
          if (shift.stars < shift.level.stars.length)
            Text(
              shift.stars == 0
                  ? strings.rushTarget(shift.level.stars.first)
                  : strings.rushNextStar(
                      shift.level.stars[shift.stars] - shift.score,
                      shift.stars + 1,
                    ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: shift.stars == 0 ? colors.error : colors.onSurface,
              ),
            ),
          if (shift.level.nextInTour case final next? when shift.stars > 0) ...[
            SizedBox(height: 8.h),
            AppPlatformElevatedButton(
              key: const ValueKey('rush-next-city'),
              text: strings.rushNextCity(rushMapName(context, next.map)),
              onPressed: () => notifier.start(next),
            ),
          ],
          SizedBox(height: 8.h),
          Row(
            children: [
              Expanded(
                child: AppPlatformElevatedButton(
                  key: const ValueKey('rush-replay'),
                  text: strings.rushReplay,
                  onPressed: () => notifier.start(shift.level),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: AppPlatformOutlinedButton(
                  key: const ValueKey('rush-levels'),
                  text: strings.rushAllShifts,
                  onPressed: notifier.leave,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Three stars, filled for the ones won.
class RushStars extends StatelessWidget {
  const RushStars({super.key, required this.stars, this.size = 20});

  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < 3; index++)
          Icon(
            index < stars ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size.r,
            color: index < stars ? colors.tertiary : colors.outline,
          ),
      ],
    );
  }
}

/// Returns the localized name of the city [map].
String rushMapName(BuildContext context, RushMap map) {
  final strings = context.localization;
  return switch (map) {
    RushMap.homeTown => strings.mapHomeTown,
    RushMap.harbor => strings.mapHarbor,
    RushMap.oldTown => strings.mapOldTown,
  };
}
