import '../../../../generated/l10n.dart';
import 'delivery_plan.dart';

/// Builds the spoiler-free text a player shares after a daily challenge.
String dailyShareText({
  required AppLocalizations strings,
  required String day,
  required DeliveryPlan plan,
  required int? best,
  required int streak,
}) {
  final percent = best == null || best <= 0
      ? null
      : (plan.profit * 100 / best).round().clamp(0, 100);
  return [
    strings.shareHeader(day),
    percent == null
        ? strings.shareCoins(plan.profit)
        : strings.shareScore(plan.profit, percent),
    plan.stops.map((stop) => stop.isOnTime ? '🟩' : '🟥').join(),
    if (streak > 1) strings.shareStreak(streak),
  ].join('\n');
}
