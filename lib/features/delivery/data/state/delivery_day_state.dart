import 'package:equatable/equatable.dart';

import '../model/achievement.dart';
import '../model/city_project.dart';
import '../model/daily_offers.dart';
import '../model/dispatch_rule.dart';
import '../model/garage.dart';
import '../model/delivery_plan.dart';
import '../model/prototype_day.dart';
import '../model/road_graph.dart';
import '../model/shift_challenge.dart';

enum DeliveryPhase { planning, delivering, summary }

class DeliveryDayState extends Equatable {
  DeliveryDayState({
    List<DeliveryOrder> selected = const [],
    this.phase = DeliveryPhase.planning,
    this.dispatchedPlan,
    this.day = 1,
    this.saveFailed = false,
    this.onTime = 0,
    this.garage = const Garage.initial(),
    this.daily,
    this.doubledProfit = false,
    this.vipClaimed = false,
    this.tutorialSkipped = false,
    this.openingCoins = prototypeStartingCoins,
    this.coins = prototypeStartingCoins,
    this.rankedShift = true,
    Map<int, Set<ShiftStamp>> stamps = const {},
    Set<CityProject> projects = const {},
    this.rule,
    this.helperPlan,
    Set<Achievement> achievements = const {},
    List<Achievement> fresh = const [],
  }) : selected = List.unmodifiable(selected),
       achievements = Set.unmodifiable(achievements),
       fresh = List.unmodifiable(fresh),
       projects = Set.unmodifiable(projects),
       stamps = Map.unmodifiable({
         for (final entry in stamps.entries)
           entry.key: Set<ShiftStamp>.unmodifiable(entry.value),
       });

  final List<DeliveryOrder> selected;
  final DeliveryPhase phase;
  final DeliveryPlan? dispatchedPlan;
  final int coins;
  final int day;
  final bool saveFailed;
  final int onTime;
  District get district => District.current(day, onTime);
  final Garage garage;
  final DailyOffers? daily;
  final bool doubledProfit;
  final bool vipClaimed;
  final bool tutorialSkipped;
  final int openingCoins;
  final bool rankedShift;
  final Map<int, Set<ShiftStamp>> stamps;
  final Set<CityProject> projects;
  final DispatchRule? rule;
  final DeliveryPlan? helperPlan;
  final Set<Achievement> achievements;
  final List<Achievement> fresh;

  /// Returns the profit of the dispatched route and the auto-dispatched one.
  int get shiftProfit =>
      (dispatchedPlan?.profit ?? 0) + (helperPlan?.profit ?? 0);

  /// Returns the on-time stops of both routes.
  int get shiftOnTime =>
      (dispatchedPlan?.onTimeCount ?? 0) + (helperPlan?.onTimeCount ?? 0);

  /// Returns the rule when it can launch a vehicle other than the active one.
  DispatchRule? get activeRule {
    final current = rule;
    if (current == null ||
        current.paused ||
        current.vehicle == garage.active ||
        !garage.owned.contains(current.vehicle)) {
      return null;
    }
    return current;
  }

  /// Returns today's roads with every built city project.
  RoadGraph roadsFor(RoadGraph base) =>
      withCityProjects(daily?.graph ?? base, projects);
  Set<ShiftStamp> get todayStamps => stamps[day] ?? const {};
  int get campaignStamps => stamps.entries
      .where((entry) => entry.key <= 30)
      .fold(0, (total, entry) => total + entry.value.length);

  bool canAdvance(ShiftChallenge? challenge) =>
      phase == DeliveryPhase.summary &&
      (!rankedShift ||
          challenge?.canClear != true ||
          todayStamps.contains(ShiftStamp.cleared));
  List<DeliveryOrder> get offers => daily?.orders ?? prototypeOffers;

  DeliveryDayState update({
    List<DeliveryOrder>? selected,
    DeliveryPhase? phase,
    DeliveryPlan? dispatchedPlan,
    int? coins,
    Garage? garage,
    int? openingCoins,
    bool saveFailed = false,
    DailyOffers? daily,
    bool? doubledProfit,
    bool? vipClaimed,
    bool? tutorialSkipped,
    Map<int, Set<ShiftStamp>>? stamps,
    Set<CityProject>? projects,
    DispatchRule? rule,
    bool clearRule = false,
    DeliveryPlan? helperPlan,
    Set<Achievement>? achievements,
    List<Achievement> fresh = const [],
  }) => DeliveryDayState(
    achievements: achievements ?? this.achievements,
    fresh: fresh,
    projects: projects ?? this.projects,
    rule: clearRule ? null : rule ?? this.rule,
    helperPlan: helperPlan ?? this.helperPlan,
    day: day,
    rankedShift: rankedShift,
    stamps: stamps ?? this.stamps,
    saveFailed: saveFailed,
    onTime: onTime,
    daily: daily ?? this.daily,
    doubledProfit: doubledProfit ?? this.doubledProfit,
    vipClaimed: vipClaimed ?? this.vipClaimed,
    tutorialSkipped: tutorialSkipped ?? this.tutorialSkipped,
    garage: garage ?? this.garage,
    openingCoins: openingCoins ?? this.openingCoins,
    selected: selected ?? this.selected,
    phase: phase ?? this.phase,
    dispatchedPlan: dispatchedPlan ?? this.dispatchedPlan,
    coins: coins ?? this.coins,
  );

  @override
  List<Object?> get props => [
    selected,
    phase,
    dispatchedPlan,
    coins,
    day,
    saveFailed,
    onTime,
    daily,
    openingCoins,
    garage,
    doubledProfit,
    vipClaimed,
    tutorialSkipped,
    rankedShift,
    stamps,
    projects,
    rule,
    helperPlan,
    achievements,
    fresh,
  ];
}
