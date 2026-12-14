import 'delivery_plan.dart';
import 'road_graph.dart';
import 'shift_challenge.dart';

/// The best routes a shift's offers allow for one vehicle.
class RouteBenchmark {
  RouteBenchmark({
    required this.mostProfit,
    required this.mostStars,
    required Map<int, DeliveryPlan> stampRoutes,
  }) : _stampRoutes = Map.unmodifiable(stampRoutes);

  static const maxStops = 4;

  final DeliveryPlan mostProfit;
  final DeliveryPlan mostStars;

  final Map<int, DeliveryPlan> _stampRoutes;

  /// Returns the stamps for the highest-stamp route.
  Set<ShiftStamp> starsOf(ShiftChallenge? challenge) =>
      challenge?.earnedBy(mostStars) ?? const {};

  /// Finds the route that adds the most missing stamps.
  DeliveryPlan? forMissingStamps(Set<ShiftStamp> kept) {
    final keptMask = _stampMask(kept);
    DeliveryPlan? best;
    var bestCount = 0;
    for (final entry in _stampRoutes.entries) {
      final missing = entry.key & ~keptMask;
      final count = ShiftStamp.values
          .where((stamp) => missing & (1 << stamp.index) != 0)
          .length;
      if (count > bestCount ||
          (count > 0 &&
              count == bestCount &&
              entry.value.profit > best!.profit)) {
        best = entry.value;
        bestCount = count;
      }
    }
    return best;
  }
}

int _stampMask(Set<ShiftStamp> stamps) =>
    stamps.fold(0, (mask, stamp) => mask | (1 << stamp.index));

/// Searches every route of up to [RouteBenchmark.maxStops] stops for the best ones.
RouteBenchmark? benchmarkRoutes({
  required RoadGraph graph,
  required DeliveryVehicle vehicle,
  required List<DeliveryOrder> offers,
  required double shiftMinutes,
  DeliveryPair? pair,
  ShiftChallenge? challenge,
}) {
  DeliveryPlan? mostProfit;
  DeliveryPlan? mostStars;
  var bestStars = -1;
  final stampRoutes = <int, DeliveryPlan>{};

  void consider(List<DeliveryOrder> route) {
    final plan = planDelivery(
      graph: graph,
      vehicle: vehicle,
      orders: route,
      shiftMinutes: shiftMinutes,
      pair: pair,
    );
    if (!plan.canDispatch) return;
    if (mostProfit == null || plan.profit > mostProfit!.profit) {
      mostProfit = plan;
    }
    final earned = challenge?.earnedBy(plan) ?? const <ShiftStamp>{};
    final mask = _stampMask(earned);
    final prior = stampRoutes[mask];
    if (prior == null || plan.profit > prior.profit) stampRoutes[mask] = plan;
    final stars = earned.length;
    if (stars > bestStars ||
        (stars == bestStars && plan.profit > mostStars!.profit)) {
      bestStars = stars;
      mostStars = plan;
    }
  }

  void extend(List<DeliveryOrder> route, int load) {
    if (route.isNotEmpty) consider(route);
    if (route.length == RouteBenchmark.maxStops) return;
    for (final order in offers) {
      if (route.contains(order) || load + order.size > vehicle.capacity) {
        continue;
      }
      extend([...route, order], load + order.size);
    }
  }

  extend(const [], 0);
  final profit = mostProfit;
  final stars = mostStars;
  if (profit == null || stars == null) return null;
  return RouteBenchmark(
    mostProfit: profit,
    mostStars: stars,
    stampRoutes: stampRoutes,
  );
}
