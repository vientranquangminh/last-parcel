import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../gen/assets.gen.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../model/achievement.dart';
import '../model/city_project.dart';
import '../model/daily_offers.dart';
import '../model/delivery_plan.dart';
import '../model/dispatch_rule.dart';
import '../model/delivery_reward.dart';
import '../model/garage.dart';
import '../model/prototype_day.dart';
import '../model/road_graph.dart';
import '../model/route_coach.dart';
import '../model/shift_challenge.dart';
import '../repository/account_profile.dart';
import '../repository/cloud_snapshot.dart';
import '../repository/local_checkpoint.dart';
import '../state/delivery_day_state.dart';
import 'backup_account.dart';
import 'cloud_backup.dart';

final residentialRoadGraphProvider = FutureProvider<RoadGraph>((ref) async {
  final raw = await rootBundle.loadString(Assets.delivery.residentialGraph);
  final graph = RoadGraph.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  final hasInvalidOffer = prototypeOffers.any((order) {
    final node = graph.nodes[order.destinationNodeId];
    return node?.kind != RoadNodeKind.delivery ||
        node?.districtId != graph.depot.districtId;
  });
  if (hasInvalidOffer) {
    throw const FormatException(
      'An order has no delivery stop in the prototype district.',
    );
  }
  final bike = prototypeBicycle;
  if (!graph.canServeDistrict(
    graph.depot.districtId,
    vehicleSpeedKph: bike.speedKph,
    vehicleTag: bike.tag,
  )) {
    throw const FormatException('The prototype district is unreachable.');
  }
  return graph;
});

typedef GameSession = ({
  RoadGraph graph,
  LocalCheckpoint? store,
  DeliveryDayState initial,
  CloudBackup? cloud,
});

final backupFirestoreProvider = Provider<FirebaseFirestore>((ref) {
  final firestore = FirebaseFirestore.instance;
  firestore.settings = firestore.settings.copyWith(persistenceEnabled: false);
  return firestore;
});

final gameSessionProvider = FutureProvider<GameSession>((ref) async {
  final graphFuture = ref.watch(residentialRoadGraphProvider.future);
  final uidFuture = ref.watch(
    backupUserProvider.selectAsync(
      (user) => user?.emailVerified == true ? user!.uid : null,
    ),
  );
  final graph = await graphFuture;
  final uid = await uidFuture;
  final root = await getApplicationSupportDirectory();
  final guest = LocalCheckpoint(root);
  if (uid == null) {
    return (
      graph: graph,
      store: guest,
      initial: guest.load(graph),
      cloud: null,
    );
  }
  final profile = AccountProfile(root, uid);
  final store = LocalCheckpoint(profile.directory);
  final initial = store.load(graph);
  final cloud = CloudBackup(
    store: store,
    guest: guest,
    graph: graph,
    deletionPending: () => profile.deletionPending,
    remote: FirestoreSnapshots(ref.read(backupFirestoreProvider), uid),
  );
  ref.onDispose(cloud.dispose);
  unawaited(Future<void>.microtask(cloud.start));
  return (graph: graph, store: store, initial: initial, cloud: cloud);
});

final deliveryDayProvider =
    NotifierProvider<DeliveryDayNotifier, DeliveryDayState>(
      DeliveryDayNotifier.new,
    );

class DeliveryDayNotifier extends Notifier<DeliveryDayState> {
  @override
  DeliveryDayState build() =>
      ref.watch(gameSessionProvider).asData?.value.initial ??
      DeliveryDayState();

  void _commit(DeliveryDayState next) {
    try {
      final session = ref.read(gameSessionProvider).asData?.value;
      session?.store?.save(next);
      state = next;
      session?.cloud?.checkpointChanged();
    } on FileSystemException {
      state = next.update(saveFailed: true);
    }
  }

  void retrySave() => _commit(state.update());

  /// Returns the achievements in [reached] that are not yet unlocked.
  List<Achievement> _newly(Set<Achievement> reached) => [
    for (final achievement in Achievement.values)
      if (reached.contains(achievement) &&
          !state.achievements.contains(achievement))
        achievement,
  ];

  /// Returns [next] with the newly reached achievements paid out once.
  DeliveryDayState _grant(DeliveryDayState next, Set<Achievement> reached) {
    final fresh = _newly(reached);
    if (fresh.isEmpty) return next;
    final reward = fresh.fold(0, (total, item) => total + item.reward);
    _logAchievements(fresh);
    return next.update(
      selected: next.selected,
      achievements: {...next.achievements, ...fresh},
      fresh: fresh,
      coins: next.coins + reward,
      openingCoins: next.openingCoins + reward,
    );
  }

  void _logAchievements(List<Achievement> fresh) {
    for (final achievement in fresh) {
      GameDiagnostics.event('achievement_unlocked', {
        'achievement': achievement.name,
        'day': state.day,
      });
    }
  }

  void toggle(DeliveryOrder order) {
    if (state.phase != DeliveryPhase.planning ||
        !state.offers.contains(order)) {
      return;
    }
    final selected = [...state.selected];
    if (!selected.remove(order)) selected.add(order);
    _commit(state.update(selected: selected));
  }

  void moveEarlier(DeliveryOrder order) {
    if (state.phase != DeliveryPhase.planning) return;
    final index = state.selected.indexOf(order);
    if (index <= 0) return;
    final selected = [...state.selected]
      ..removeAt(index)
      ..insert(index - 1, order);
    _commit(state.update(selected: selected));
  }

  /// Loads the best route into the plan so testers can see the answer.
  void showAnswer(RoadGraph graph) {
    if (state.phase != DeliveryPhase.planning) return;
    final routes = benchmark(graph);
    final best =
        routes?.forMissingStamps(state.todayStamps) ?? routes?.mostStars;
    if (best == null) return;
    _commit(
      state.update(selected: [for (final stop in best.stops) stop.order]),
    );
    GameDiagnostics.event('answer_shown', {'day': state.day});
  }

  DeliveryPlan preview(RoadGraph graph) => planDelivery(
    graph: graph,
    vehicle: state.garage.vehicle,
    orders: state.selected,
    shiftMinutes: prototypeShiftMinutes,
    pair: state.daily?.pair,
  );

  Object? _benchmarkKey;
  RouteBenchmark? _benchmark;

  /// Returns the best routes the current offers allow for the active vehicle.
  RouteBenchmark? benchmark(RoadGraph graph, {bool reserveHelper = true}) {
    final helperStops = reserveHelper ? state.helperPlan?.stops : null;
    final key = (
      state.daily,
      state.day,
      state.garage.vehicle,
      state.projects.length,
      state.offers.length,
      helperStops,
    );
    if (key == _benchmarkKey) return _benchmark;
    final reserved = {
      for (final stop in helperStops ?? const <DeliveryStop>[]) stop.order.id,
    };
    _benchmarkKey = key;
    return _benchmark = benchmarkRoutes(
      graph: graph,
      vehicle: state.garage.vehicle,
      offers: [
        for (final order in state.offers)
          if (!reserved.contains(order.id)) order,
      ],
      shiftMinutes: prototypeShiftMinutes,
      pair: state.daily?.pair,
      challenge: challenge,
    );
  }

  /// Plans the route the dispatch rule would launch beside the current plan.
  DeliveryPlan? helperPreview(RoadGraph graph) {
    final rule = state.activeRule;
    if (rule == null) return null;
    return planAutoDispatch(
      graph: graph,
      vehicle: state.garage.select(rule.vehicle).vehicle,
      rule: rule,
      offers: state.offers,
      reserved: state.selected,
      shiftMinutes: prototypeShiftMinutes,
    );
  }

  /// Saves [rule], or clears it when null, while the shift is being planned.
  void setRule(DispatchRule? rule) {
    if (state.phase != DeliveryPhase.planning ||
        (rule != null &&
            (!rule.isValid || !state.garage.owned.contains(rule.vehicle)))) {
      return;
    }
    _commit(state.update(rule: rule, clearRule: rule == null));
  }

  bool dispatch(RoadGraph graph) {
    if (state.phase != DeliveryPhase.planning) return false;
    final plan = preview(graph);
    if (!plan.canDispatch) return false;
    final helper = helperPreview(graph);
    _commit(
      state.update(
        selected: state.selected,
        phase: DeliveryPhase.delivering,
        dispatchedPlan: plan,
        helperPlan: helper,
        coins: state.coins,
      ),
    );
    if (helper != null) {
      GameDiagnostics.event('auto_dispatched', {
        'day': state.day,
        'vehicle': state.rule!.vehicle.name,
        'stops': helper.stops.length,
      });
    }
    GameDiagnostics.event('route_confirmed', {
      'day': state.day,
      'stops': plan.stops.length,
      'capacity': state.garage.vehicle.capacity,
      'planned_minutes': plan.returnMinutes,
    });
    return true;
  }

  ShiftChallenge? get challenge {
    if (!state.rankedShift) return null;
    final base = ref.read(gameSessionProvider).asData?.value.graph;
    return state.daily?.challenge ??
        (base == null
            ? null
            : ShiftChallenge.forOffers(base, state.offers, day: state.day));
  }

  void settle() {
    final plan = state.dispatchedPlan;
    if (state.phase != DeliveryPhase.delivering || plan == null) return;
    final earned = challenge?.earnedBy(plan) ?? const <ShiftStamp>{};
    final stamps = {...state.stamps};
    if (earned.isNotEmpty) {
      stamps[state.day] = {...state.todayStamps, ...earned};
    }
    final base = ref.read(gameSessionProvider).asData?.value.graph;
    final best = base == null ? null : benchmark(state.roadsFor(base));
    final reached = achievementsForShift((
      plan: plan,
      helper: state.helperPlan,
      stamps: earned,
      bestProfit: best?.mostProfit.profit,
      event: state.daily?.event,
    ));
    final fresh = _newly(reached);
    final reward = fresh.fold(0, (total, item) => total + item.reward);
    _logAchievements(fresh);
    _commit(
      state.update(
        stamps: stamps,
        selected: state.selected,
        phase: DeliveryPhase.summary,
        dispatchedPlan: plan,
        achievements: {...state.achievements, ...fresh},
        fresh: fresh,
        openingCoins: state.openingCoins + reward,
        coins: math.max(0, state.openingCoins + reward + state.shiftProfit),
      ),
    );
    GameDiagnostics.event('day_completed', {
      'day': state.day,
      'profit': plan.profit,
      'on_time': plan.onTimeCount,
      'late': plan.lateCount,
      'distance_m': plan.distanceMeters,
      'shift_stamps': earned.length,
    });
  }

  void selectVehicle(FleetVehicle target) {
    final garage = state.garage;
    final cost = garage.owned.contains(target) ? 0 : target.price;
    _purchase(garage.select(target), cost);
  }

  void upgrade(Upgrade upgrade) {
    final price = state.garage.price(upgrade);
    if (price != null) _purchase(state.garage.upgrade(upgrade), price);
  }

  /// Builds [project] with earned coins while the shift is being planned.
  void buildProject(CityProject project) {
    if (state.phase != DeliveryPhase.planning ||
        state.projects.contains(project) ||
        project.price > state.coins) {
      return;
    }
    _commit(
      _grant(
        state.update(
          projects: {...state.projects, project},
          coins: state.coins - project.price,
          openingCoins: state.openingCoins - project.price,
        ),
        {Achievement.greenwayBuilt},
      ),
    );
    GameDiagnostics.event('city_project_built', {
      'project': project.name,
      'day': state.day,
    });
  }

  void _purchase(Garage garage, int cost) {
    if (state.phase != DeliveryPhase.planning || cost > state.coins) return;
    _commit(
      state.update(
        garage: garage,
        coins: state.coins - cost,
        openingCoins: state.openingCoins - cost,
      ),
    );
  }

  bool canEarn(DeliveryReward reward, RoadGraph graph) {
    if (state.saveFailed) return false;
    return switch (reward) {
      DeliveryReward.doubleProfit =>
        state.phase == DeliveryPhase.summary &&
            !state.doubledProfit &&
            state.shiftProfit > 0,
      DeliveryReward.vipContract =>
        state.phase == DeliveryPhase.planning &&
            !state.vipClaimed &&
            vipOffer(state.day, graph) != null,
      DeliveryReward.trialHint || DeliveryReward.careerBoost => false,
    };
  }

  bool claimReward(
    DeliveryReward reward,
    DeliveryDayState checkpoint,
    RoadGraph graph,
  ) {
    if (!identical(state, checkpoint) || !canEarn(reward, graph)) return false;
    switch (reward) {
      case DeliveryReward.doubleProfit:
        final profit = state.shiftProfit;
        _commit(
          state.update(
            doubledProfit: true,
            openingCoins: state.openingCoins + profit,
            coins: state.coins + profit,
          ),
        );
      case DeliveryReward.vipContract:
        _commit(
          state.update(
            vipClaimed: true,
            daily: DailyOffers(
              graph,
              [...state.offers, vipOffer(state.day, graph)!],
              pair: state.daily?.pair,
              day: state.day,
              event: state.daily?.event,
            ),
          ),
        );
      case DeliveryReward.trialHint || DeliveryReward.careerBoost:
        return false;
    }
    GameDiagnostics.event('ad_rewarded', {
      'placement': reward.name,
      'day': state.day,
    });
    return true;
  }

  void skipTutorial() {
    if (state.phase != DeliveryPhase.planning || state.tutorialSkipped) return;
    _commit(state.update(tutorialSkipped: true));
  }

  void replay({DeliveryPlan? suggestion}) {
    if (state.phase != DeliveryPhase.summary) return;
    GameDiagnostics.event('shift_retried', {
      'day': state.day,
      'earned_stamps': state.todayStamps.length,
    });
    _commit(
      DeliveryDayState(
        selected: [
          for (final stop in suggestion?.stops ?? const <DeliveryStop>[])
            stop.order,
        ],
        day: state.day,
        rankedShift: state.rankedShift,
        stamps: state.stamps,
        projects: state.projects,
        achievements: state.achievements,
        rule: state.rule,
        onTime: state.onTime,
        garage: state.garage,
        daily: state.daily,
        doubledProfit: state.doubledProfit,
        vipClaimed: state.vipClaimed,
        tutorialSkipped: state.tutorialSkipped,
        openingCoins: state.openingCoins,
        coins: state.openingCoins,
      ),
    );
  }

  void nextDay() {
    if (!state.canAdvance(challenge)) return;
    final base = ref.read(residentialRoadGraphProvider).requireValue;
    final day = state.day + 1;
    if (day == 4 && !state.tutorialSkipped) {
      GameDiagnostics.event('tutorial_completed', {'day': state.day});
    }
    final onTime = state.onTime + state.shiftOnTime;
    final next = DeliveryDayState(
      day: day,
      stamps: {
        for (final entry in state.stamps.entries)
          if (entry.key <= 30) entry.key: entry.value,
      },
      projects: state.projects,
      achievements: state.achievements,
      rule: state.rule,
      onTime: onTime,
      garage: state.garage,
      tutorialSkipped: state.tutorialSkipped,
      daily: generateDay(
        base,
        day,
        onTime: onTime,
        capacity: state.garage.maxCapacity,
      ),
      openingCoins: state.coins,
      coins: state.coins,
    );
    _commit(_grant(next, achievementsForProgress(day, next.district)));
  }
}
