import 'delivery_plan.dart';
import 'road_graph.dart';
import 'shift_challenge.dart';

/// The best routes a shift's offers allow for one vehicle.
class RouteBenchmark {
  const RouteBenchmark({required this.mostProfit, required this.mostStars});

  static const maxStops = 4;

  final DeliveryPlan mostProfit;
  final DeliveryPlan mostStars;

  /// Returns the stamps [challenge] awards for the most-stars route.
  Set<ShiftStamp> starsOf(ShiftChallenge? challenge) =>
      challenge?.earnedBy(mostStars) ?? const {};
}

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
    final stars = challenge?.earnedBy(plan).length ?? 0;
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
  return RouteBenchmark(mostProfit: profit, mostStars: stars);
}
