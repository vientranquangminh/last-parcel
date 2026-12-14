import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_params.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../data/model/delivery_plan.dart';
import '../../data/model/route_coach.dart';
import '../../data/model/shift_challenge.dart';
import 'delivery_map.dart';

/// Three shift stamps that pop in one after another when the result opens.
class ShiftResultStars extends StatefulWidget {
  const ShiftResultStars({super.key, required this.earned, required this.kept});

  final Set<ShiftStamp> earned;
  final Set<ShiftStamp> kept;

  @override
  State<ShiftResultStars> createState() => _ShiftResultStarsState();
}

class _ShiftResultStarsState extends State<ShiftResultStars>
    with SingleTickerProviderStateMixin {
  late final _pop = AnimationController(
    vsync: this,
    duration: AppParams.starPopDuration,
  )..forward();

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final strings = context.localization;
    final count = {...widget.earned, ...widget.kept}.length;
    return Semantics(
      label: strings.shiftStampCount(count),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, stamp) in ShiftStamp.values.indexed)
              ScaleTransition(
                scale: CurvedAnimation(
                  parent: _pop,
                  curve: Interval(
                    index / 4,
                    (index + 2) / 4,
                    curve: Curves.elasticOut,
                  ),
                ),
                child: Icon(
                  widget.earned.contains(stamp) || widget.kept.contains(stamp)
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: (index == 1 ? 32 : 26).r,
                  color: widget.earned.contains(stamp)
                      ? colors.secondary
                      : widget.kept.contains(stamp)
                      ? colors.primary
                      : colors.outline,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A coin total that counts up from zero when the result opens.
class CoinCountUp extends StatelessWidget {
  const CoinCountUp({super.key, required this.coins, this.style});

  final int coins;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: coins.toDouble()),
      duration: AppParams.countUpDuration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Text(
        strings.coachEarned(value.round()),
        style: style,
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Compares the shift's route with the best one and offers to show it.
class RouteCoachCard extends StatefulWidget {
  const RouteCoachCard({
    super.key,
    required this.plan,
    required this.benchmark,
    required this.challenge,
    required this.stamps,
  });

  final DeliveryPlan plan;
  final RouteBenchmark benchmark;
  final ShiftChallenge? challenge;
  final Set<ShiftStamp> stamps;

  @override
  State<RouteCoachCard> createState() => _RouteCoachCardState();
}

class _RouteCoachCardState extends State<RouteCoachCard> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final best = widget.benchmark.mostProfit;
    final starRoute = widget.benchmark.mostStars;
    final gap = best.profit - widget.plan.profit;
    final bestStars = {
      ...widget.stamps,
      ...widget.benchmark.starsOf(widget.challenge),
    }.length;
    final missingStars = bestStars > widget.stamps.length;
    String stops(DeliveryPlan route) => route.stops
        .map((stop) => deliveryDestination(context, stop.order))
        .join(' → ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gap <= 0 ? strings.coachBestFound : strings.coachMoreProfit(gap),
          style: theme.textTheme.titleSmall?.copyWith(
            color: gap <= 0 ? colors.primary : colors.error,
          ),
        ),
        if (missingStars)
          Text(
            strings.coachMoreStars(bestStars),
            style: theme.textTheme.bodySmall,
          ),
        if (gap > 0 || missingStars)
          _revealed
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 4.h),
                    if (gap > 0)
                      Text(
                        strings.coachBestRoute(stops(best), best.profit),
                        style: theme.textTheme.bodyMedium,
                      ),
                    if (missingStars)
                      Text(
                        strings.coachStarsRoute(stops(starRoute), bestStars),
                        style: theme.textTheme.bodyMedium,
                      ),
                  ],
                )
              : AppPlatformTextButton(
                  text: strings.coachShowBest,
                  onPressed: () => setState(() => _revealed = true),
                ),
      ],
    );
  }
}
