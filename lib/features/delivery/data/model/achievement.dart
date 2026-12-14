import 'daily_offers.dart';
import 'delivery_plan.dart';
import 'shift_challenge.dart';

/// A campaign milestone that pays coins once when first reached.
enum Achievement {
  firstClear(20),
  fullStamps(40),
  perfectRoute(30),
  rainRunner(40),
  rushHourExpress(40),
  greenwayBuilt(30),
  fleetRoute(40),
  commercialOpen(50),
  industrialOpen(80),
  campaignDay30(150);

  const Achievement(this.reward);

  final int reward;
}

/// What a settled shift did, for checking achievements.
typedef ShiftRecord = ({
  DeliveryPlan plan,
  DeliveryPlan? helper,
  Set<ShiftStamp> stamps,
  int? bestProfit,
  DayEvent? event,
});

/// Returns the achievements a settled shift reaches.
Set<Achievement> achievementsForShift(ShiftRecord shift) {
  final plan = shift.plan;
  return {
    if (shift.stamps.contains(ShiftStamp.cleared)) Achievement.firstClear,
    if (shift.stamps.length == ShiftStamp.values.length) Achievement.fullStamps,
    if (shift.bestProfit case final best?
        when plan.stops.isNotEmpty && plan.profit >= best)
      Achievement.perfectRoute,
    if (shift.event == DayEvent.rain &&
        plan.stops.isNotEmpty &&
        plan.lateCount == 0)
      Achievement.rainRunner,
    if (shift.event == DayEvent.rushHour &&
        plan.stops.any(
          (stop) => stop.order.type == OrderType.express && stop.isOnTime,
        ))
      Achievement.rushHourExpress,
    if (shift.helper case final helper? when helper.onTimeCount > 0)
      Achievement.fleetRoute,
  };
}

/// Returns the achievements reached by arriving on [day] in [district].
Set<Achievement> achievementsForProgress(int day, District district) => {
  if (district.index >= District.commercial.index) Achievement.commercialOpen,
  if (district.index >= District.industrial.index) Achievement.industrialOpen,
  if (day >= 30) Achievement.campaignDay30,
};
