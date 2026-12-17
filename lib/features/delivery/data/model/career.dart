import 'dart:math' as math;

import 'delivery_trial.dart';
import 'trial_campaign.dart';

enum CareerStage { courier, shop, carrier, crisis, company }

enum LifeGoal {
  scooter(CareerStage.courier, 150),
  ring(CareerStage.courier, 350),
  wedding(CareerStage.courier, 750),
  depot(CareerStage.shop, 700),
  van(CareerStage.shop, 1200, vans: 1),
  house(CareerStage.shop, 2800),
  baby(CareerStage.carrier, 2500),
  harbor(CareerStage.carrier, 4500),
  fleet(CareerStage.carrier, 6500, vans: 2),
  repair(CareerStage.crisis, 2500),
  bank(CareerStage.crisis, 4000),
  rival(CareerStage.crisis, 5000, vans: 1),
  city(CareerStage.company, 5000),
  university(CareerStage.company, 7000),
  retire(CareerStage.company, 8500);

  const LifeGoal(this.stage, this.cost, {this.vans = 0});

  final CareerStage stage;
  final int cost;
  final int vans;

  static List<LifeGoal> of(CareerStage stage) =>
      values.where((goal) => goal.stage == stage).toList();
}

/// A disaster announced ahead of a story level, with the odds the forecast shows.
class CareerDisaster {
  const CareerDisaster(
    this.level,
    this.odds, {
    this.chance = 100,
    this.surprise = false,
  });

  final int level;
  final Map<TrialHazardKind, int> odds;
  final int chance;
  final bool surprise;

  int get hintAt => level - 3;

  /// The kind the rumours point at: the most likely one, which may not be the one that comes.
  TrialHazardKind get rumoured => odds.entries
      .reduce((best, entry) => entry.value > best.value ? entry : best)
      .key;
}

/// What a finished level paid, before and after upkeep and debt.
class CareerPayout {
  const CareerPayout({
    required this.deliveries,
    required this.bonus,
    required this.business,
    required this.upkeep,
    required this.repaid,
    this.recovery = false,
    this.replay = false,
  });

  final int deliveries;
  final int bonus;
  final int business;
  final int upkeep;
  final int repaid;
  final bool recovery;
  final bool replay;

  int get earned => deliveries + bonus + business;
  int get net => earned - upkeep - repaid;
}

/// What a disaster cost once defenses, insurance and the level result were counted.
class CareerLoss {
  const CareerLoss({
    required this.kind,
    required this.exposure,
    required this.defended,
    required this.insured,
    required this.performance,
    required this.vansLost,
    required this.borrowed,
    required this.recoveryLevels,
  });

  final TrialHazardKind kind;
  final int exposure;
  final int defended;
  final int insured;
  final int performance;
  final int vansLost;
  final int borrowed;
  final int recoveryLevels;

  int get total => exposure - defended - insured + performance;
}

class FleetSetback {
  const FleetSetback(this.vehicle, this.towCost, this.repairCost);

  final TrialVehicle vehicle;
  final int towCost;
  final int repairCost;
}

/// John's career: savings, life goals, vans, defenses, debt and the disasters already faced.
class Career {
  Career({
    this.seed = 1,
    this.savings = 0,
    this.debt = 0,
    this.vans = 0,
    this.insured = false,
    this.claims = 0,
    this.recovery = 0,
    this.retired = false,
    Map<TrialHazardKind, int>? defenses,
    Set<LifeGoal>? goals,
    Map<int, TrialHazardKind>? faced,
    Set<String>? seen,
    Set<int>? spared,
    this.adDay = '',
    this.adsWatched = 0,
    this.drive,
    Map<TrialVehicle, int>? repairBills,
    Set<TrialVehicle>? soldVehicles,
    Set<int>? setbacksSeen,
  }) : repairBills = repairBills ?? {},
       soldVehicles = soldVehicles ?? {},
       setbacksSeen = setbacksSeen ?? {},
       defenses = defenses ?? {},
       goals = goals ?? {},
       faced = faced ?? {},
       seen = seen ?? {},
       spared = spared ?? {};

  factory Career.fromJson(Map<String, Object?> json) => Career(
    seed: json['seed'] as int? ?? 1,
    savings: json['savings'] as int? ?? 0,
    debt: json['debt'] as int? ?? 0,
    vans: json['vans'] as int? ?? 0,
    insured: json['insured'] as bool? ?? false,
    claims: json['claims'] as int? ?? 0,
    recovery: json['recovery'] as int? ?? 0,
    retired: json['retired'] as bool? ?? false,
    defenses: {
      for (final MapEntry(:key, :value)
          in ((json['defenses'] as Map?) ?? const {}).entries)
        ?_hazard(key as String): value as int,
    },
    goals: {
      for (final name in (json['goals'] as List?) ?? const [])
        ?LifeGoal.values.where((goal) => goal.name == name).firstOrNull,
    },
    faced: {
      for (final MapEntry(:key, :value)
          in ((json['faced'] as Map?) ?? const {}).entries)
        int.parse(key as String): ?_hazard(value as String),
    },
    seen: {...((json['seen'] as List?) ?? const []).cast<String>()},
    spared: {...((json['spared'] as List?) ?? const []).cast<int>()},
    repairBills: {
      for (final v in TrialVehicle.values)
        if ((json['repairBills'] as Map?)?[v.name] case final int bill
            when bill > 0)
          v: bill,
    },
    soldVehicles: {
      for (final v in TrialVehicle.values)
        if ((json['soldVehicles'] as List?)?.contains(v.name) == true) v,
    },
    setbacksSeen: {
      ...((json['setbacksSeen'] as List?) ?? const []).cast<int>(),
    },
    adDay: json['adDay'] as String? ?? '',
    adsWatched: json['adsWatched'] as int? ?? 0,
    drive: TrialVehicle.values
        .where((vehicle) => vehicle.name == json['vehicle'])
        .firstOrNull,
  );

  static const maxVans = 8;
  static const adsPerDay = 3;
  static const replayShare = .3;
  static const maxUpkeepShare = .25;
  static const adBoost = .5;
  static const recoveryBoost = 1.5;
  static const _rates = [10, 16, 26, 24, 40];
  static const _vanIncome = [0, 9, 13, 13, 18];
  static const _vanPrices = [0, 500, 750, 750, 1100];
  static const _premiums = [1, 2, 4, 4, 6];
  static const _upkeep = [1, 1, 2, 2, 3];
  static const _baseDamage = [300, 1200, 2500, 4000, 6000];
  static const _reputation = [55, 125, 205, 275, 0];
  static const _defensePrices = {
    TrialHazardKind.rain: 90,
    TrialHazardKind.heat: 110,
    TrialHazardKind.storm: 220,
    TrialHazardKind.flood: 300,
    TrialHazardKind.quake: 420,
  };
  static const _severity = {
    TrialHazardKind.rain: .2,
    TrialHazardKind.heat: .2,
    TrialHazardKind.storm: .35,
    TrialHazardKind.flood: .45,
    TrialHazardKind.quake: .6,
  };

  /// The story's disasters, in level order.
  static const disasters = [
    CareerDisaster(14, {TrialHazardKind.rain: 100}, chance: 75),
    CareerDisaster(
      20,
      {TrialHazardKind.storm: 100},
      chance: 55,
      surprise: true,
    ),
    CareerDisaster(26, {
      TrialHazardKind.heat: 60,
      TrialHazardKind.rain: 40,
    }, chance: 65),
    CareerDisaster(44, {
      TrialHazardKind.flood: 70,
      TrialHazardKind.rain: 30,
    }, chance: 70),
    CareerDisaster(58, {
      TrialHazardKind.storm: 60,
      TrialHazardKind.heat: 40,
    }, chance: 60),
    CareerDisaster(
      70,
      {TrialHazardKind.flood: 60, TrialHazardKind.storm: 40},
      chance: 60,
      surprise: true,
    ),
    CareerDisaster(78, {
      TrialHazardKind.flood: 50,
      TrialHazardKind.storm: 50,
    }, chance: 70),
    CareerDisaster(96, {
      TrialHazardKind.heat: 50,
      TrialHazardKind.storm: 50,
    }, chance: 60),
    CareerDisaster(108, {TrialHazardKind.quake: 100}, chance: 80),
    CareerDisaster(
      115,
      {TrialHazardKind.quake: 65, TrialHazardKind.storm: 35},
      chance: 55,
      surprise: true,
    ),
    CareerDisaster(122, {
      TrialHazardKind.storm: 60,
      TrialHazardKind.flood: 40,
    }, chance: 65),
    CareerDisaster(134, {
      TrialHazardKind.flood: 70,
      TrialHazardKind.rain: 30,
    }, chance: 70),
    CareerDisaster(150, {
      TrialHazardKind.heat: 60,
      TrialHazardKind.storm: 40,
    }, chance: 60),
    CareerDisaster(164, {
      TrialHazardKind.quake: 50,
      TrialHazardKind.flood: 50,
    }, chance: 75),
    CareerDisaster(176, {
      TrialHazardKind.storm: 50,
      TrialHazardKind.heat: 50,
    }, chance: 65),
  ];

  final int seed;
  int savings;
  int debt;
  int vans;
  bool insured;
  int claims;
  int recovery;
  bool retired;
  final Map<TrialHazardKind, int> defenses;
  final Set<LifeGoal> goals;
  final Map<int, TrialHazardKind> faced;
  final Set<String> seen;
  final Set<int> spared;
  final Map<TrialVehicle, int> repairBills;
  final Set<TrialVehicle> soldVehicles;
  final Set<int> setbacksSeen;
  TrialVehicle? drive;
  String adDay;
  int adsWatched;

  Map<String, Object?> toJson() => {
    'seed': seed,
    'savings': savings,
    'debt': debt,
    'vans': vans,
    'insured': insured,
    'claims': claims,
    'recovery': recovery,
    'retired': retired,
    'defenses': {
      for (final MapEntry(:key, :value) in defenses.entries) key.name: value,
    },
    'goals': [for (final goal in goals) goal.name],
    'faced': {
      for (final MapEntry(:key, :value) in faced.entries) '$key': value.name,
    },
    'seen': [...seen],
    'spared': [...spared],
    'adDay': adDay,
    'adsWatched': adsWatched,
    'vehicle': ?drive?.name,
    'repairBills': {
      for (final MapEntry(key: vehicle, value: bill) in repairBills.entries)
        vehicle.name: bill,
    },
    'soldVehicles': [for (final vehicle in soldVehicles) vehicle.name],
    'setbacksSeen': [...setbacksSeen],
  };

  static TrialHazardKind? _hazard(String name) =>
      TrialHazardKind.values.where((kind) => kind.name == name).firstOrNull;

  /// The current life stage: the first one whose goals are not all paid for.
  CareerStage get stage => CareerStage.values.firstWhere(
    (stage) => !LifeGoal.of(stage).every(goals.contains),
    orElse: () => CareerStage.company,
  );

  /// John's age in the current stage, rising with the goals bought.
  int get age {
    const starts = [24, 27, 32, 38, 43];
    const spans = [3, 5, 6, 5, 7];
    final index = stage.index;
    final done = LifeGoal.of(stage).where(goals.contains).length;
    return starts[index] + (spans[index] * done / 3).floor();
  }

  /// The next goal to save for, or null once John retired.
  LifeGoal? get nextGoal =>
      LifeGoal.values.where((goal) => !goals.contains(goal)).firstOrNull;

  /// The highest level open in the current stage; Company mode is endless.
  int get lastOpenLevel =>
      retired ? 1 << 30 : TrialCampaign.lastLevel(stage.index);

  /// Total stars needed before [goal] can be bought; only a stage's last goal asks for any.
  static int reputationFor(LifeGoal goal) =>
      goal == LifeGoal.of(goal.stage).last ? _reputation[goal.stage.index] : 0;

  /// Why [goal] cannot be bought yet, or null when it can.
  GoalBlock? blockOf(
    LifeGoal goal, {
    required int stars,
    required int cleared,
  }) {
    if (goals.contains(goal)) return GoalBlock.owned;
    if (goal != nextGoal) return GoalBlock.order;
    if (goal == LifeGoal.of(goal.stage).last &&
        cleared < TrialCampaign.lastLevel(goal.stage.index)) {
      return GoalBlock.levels;
    }
    if (stars < reputationFor(goal)) return GoalBlock.reputation;
    if (savings < goal.cost) return GoalBlock.money;
    return null;
  }

  /// Pays for [goal] and returns whether it was bought.
  bool buy(LifeGoal goal, {required int stars, required int cleared}) {
    if (blockOf(goal, stars: stars, cleared: cleared) != null) return false;
    savings -= goal.cost;
    goals.add(goal);
    vans = math.min(maxVans, vans + goal.vans);
    if (goal == LifeGoal.retire) retired = true;
    if (_vehicleOf[goal] case final vehicle?) drive = vehicle;
    return true;
  }

  static const _vehicleOf = {
    LifeGoal.scooter: TrialVehicle.scooter,
    LifeGoal.van: TrialVehicle.van,
    LifeGoal.fleet: TrialVehicle.truck,
  };

  /// The vehicles John can drive, from the rented scooter to the ones he bought.
  List<TrialVehicle> get garage => [
    TrialVehicle.rentedScooter,
    for (final MapEntry(key: goal, value: vehicle) in _vehicleOf.entries)
      if (goals.contains(goal) &&
          !soldVehicles.contains(vehicle) &&
          !repairBills.containsKey(vehicle))
        vehicle,
  ];

  /// The vehicle John drives in the next level.
  TrialVehicle get vehicle => garage.contains(drive) ? drive! : garage.last;

  int replacementPrice(TrialVehicle vehicle) => switch (vehicle) {
    TrialVehicle.rentedScooter => 0,
    TrialVehicle.scooter => 100,
    TrialVehicle.van => 650,
    TrialVehicle.truck => 1400,
  };

  bool repairVehicle(TrialVehicle vehicle) {
    final bill = repairBills[vehicle];
    if (bill == null || savings < bill) return false;
    savings -= bill;
    repairBills.remove(vehicle);
    return true;
  }

  bool sellDamagedVehicle(TrialVehicle vehicle) {
    if (repairBills.remove(vehicle) == null) return false;
    soldVehicles.add(vehicle);
    final proceeds = replacementPrice(vehicle) ~/ 3;
    final repaid = math.min(debt, proceeds);
    debt -= repaid;
    savings += proceeds - repaid;
    return true;
  }

  bool replaceVehicle(TrialVehicle vehicle) {
    final price = replacementPrice(vehicle);
    if (!soldVehicles.contains(vehicle) || savings < price) return false;
    savings -= price;
    soldVehicles.remove(vehicle);
    return true;
  }

  int discountRepair(TrialVehicle vehicle) {
    final bill = repairBills[vehicle];
    if (bill == null || bill <= 1) return 0;
    final discount = bill ~/ 2;
    repairBills[vehicle] = bill - discount;
    return discount;
  }

  /// One fleet shock per checkpoint. The rented scooter remains available.
  FleetSetback? applyFleetSetback(int level, TrialVehicle driven) {
    if (!(const {12, 53, 84, 116, 152}.contains(level)) ||
        driven == TrialVehicle.rentedScooter ||
        !garage.contains(driven) ||
        !setbacksSeen.add(level)) {
      return null;
    }
    final (tow, repair) = switch (driven) {
      TrialVehicle.scooter => (18, 45),
      TrialVehicle.van => (105, 220),
      TrialVehicle.truck => (260, 660),
      TrialVehicle.rentedScooter => (0, 0),
    };
    final towing = insured ? tow ~/ 2 : tow;
    final paid = math.min(towing, savings);
    savings -= paid;
    debt += towing - paid;
    repairBills[driven] = repair;
    drive = null;
    return FleetSetback(driven, towing, repair);
  }

  int get vanPrice => _vanPrices[stage.index];
  bool get canBuyVan =>
      stage != CareerStage.courier && vans < maxVans && savings >= vanPrice;

  /// Buys a van that adds business income to every level.
  bool buyVan() {
    if (!canBuyVan) return false;
    savings -= vanPrice;
    vans++;
    return true;
  }

  /// Sells a van for half its price, repaying debt first.
  bool sellVan() {
    if (vans == 0) return false;
    vans--;
    var cash = vanPrice ~/ 2;
    final repaid = math.min(debt, cash);
    debt -= repaid;
    cash -= repaid;
    savings += cash;
    return true;
  }

  /// Price of the next level of defense against [kind], growing by stage.
  int defensePrice(TrialHazardKind kind) =>
      (_defensePrices[kind]! * (1 + stage.index * .5) * (defenseOf(kind) + 1))
          .round();

  int defenseOf(TrialHazardKind kind) => defenses[kind] ?? 0;

  bool canDefend(TrialHazardKind kind) =>
      defenseOf(kind) < 2 && savings >= defensePrice(kind);

  /// Buys the next level of defense against [kind].
  bool defend(TrialHazardKind kind) {
    if (!canDefend(kind)) return false;
    savings -= defensePrice(kind);
    defenses[kind] = defenseOf(kind) + 1;
    return true;
  }

  /// Share of a [kind] loss the defense removes in [stage].
  double protection(TrialHazardKind kind, [CareerStage? at]) {
    final level = defenseOf(kind);
    final late = (at ?? stage).index >= CareerStage.crisis.index;
    final share = switch (level) {
      0 => 0.0,
      1 => .35,
      _ => .65,
    };
    return late && level == 1 ? share / 2 : share;
  }

  int get premium => (_premiums[stage.index] * math.pow(1.3, claims)).round();

  /// Upkeep charged on every level for defenses and insurance.
  int get upkeep =>
      defenses.values.fold(0, (total, level) => total + level) *
          _upkeep[stage.index] +
      (insured ? premium : 0);

  /// The disaster on [level]: a story one, or one every eight levels in Company mode.
  static CareerDisaster? disasterOn(int level) {
    for (final disaster in disasters) {
      if (disaster.level == level) return disaster;
    }
    if (level > TrialCampaign.levelCount &&
        (level - TrialCampaign.levelCount) % 8 == 0) {
      final kinds = TrialHazardKind.values;
      final first = kinds[level % kinds.length];
      final second = kinds[(level ~/ 8 + 2) % kinds.length];
      return CareerDisaster(
        level,
        first == second ? {first: 100} : {first: 60, second: 40},
        chance: 60,
      );
    }
    return null;
  }

  /// The disaster forecast for the levels just after [level], if any.
  static CareerDisaster? hintAfter(int level) {
    for (var ahead = 1; ahead <= 3; ahead++) {
      if (disasterOn(level + ahead) case final disaster?
          when !disaster.surprise) {
        return disaster;
      }
    }
    final own = disasterOn(level);
    return own?.surprise == true ? null : own;
  }

  /// Which rumoured disaster actually strikes on [disaster], or null when it passes by; fixed by this save.
  TrialHazardKind? strikeOf(CareerDisaster disaster) {
    if (faced[disaster.level] case final kind?) return kind;
    if (spared.contains(disaster.level)) return null;
    if ((seed * 31_337 + disaster.level * 7907) % 100 >= disaster.chance) {
      return null;
    }
    var roll = (seed * 7919 + disaster.level * 104_729) % 100;
    for (final MapEntry(:key, :value) in disaster.odds.entries) {
      if (roll < value) return key;
      roll -= value;
    }
    return disaster.odds.keys.first;
  }

  /// The level John plays for [number], under its disaster when it has one.
  DeliveryTrial levelFor(int number) {
    final disaster = disasterOn(number);
    final kind = disaster == null ? null : strikeOf(disaster);
    return kind == null
        ? TrialCampaign.forVehicle(TrialCampaign.level(number), vehicle)
        : TrialCampaign.withHazard(
            number,
            kind,
            protected: defenseOf(kind) > 0,
            vehicle: vehicle,
          );
  }

  /// Pays for a finished run of [number] and returns the payout.
  CareerPayout settle({
    required int number,
    required int onTime,
    required int newStars,
    required bool newMedal,
    required bool replay,
  }) {
    final index = TrialCampaign.chapter(number);
    final rate = _rates[index];
    var deliveries = onTime * rate;
    if (replay) deliveries = (deliveries * replayShare).round();
    final boosted = recovery > 0;
    if (boosted) {
      deliveries = (deliveries * recoveryBoost).round();
      recovery--;
    }
    final bonus = newStars * rate * 2 + (newMedal ? rate * 3 : 0);
    final business = onTime > 0 ? vans * _vanIncome[index] : 0;
    final earned = deliveries + bonus + business;
    final cost = math.min(upkeep, (earned * maxUpkeepShare).round());
    final available = math.max(0, earned - cost);
    final repaid = math.min(debt, available ~/ 2);
    debt -= repaid;
    savings += earned - cost - repaid;
    if (savings < 0) {
      debt -= savings;
      savings = 0;
    }
    return CareerPayout(
      deliveries: deliveries,
      bonus: bonus,
      business: business,
      upkeep: cost,
      repaid: repaid,
      recovery: boosted,
      replay: replay,
    );
  }

  /// Applies the disaster on [number] once, after John played it with [onTime] of [parcels].
  CareerLoss? strike({
    required int number,
    required int onTime,
    required int parcels,
  }) {
    final disaster = disasterOn(number);
    if (disaster == null || faced.containsKey(number)) return null;
    final kind = strikeOf(disaster);
    if (kind == null) {
      spared.add(number);
      return null;
    }
    faced[number] = kind;
    final at = CareerStage.values[TrialCampaign.chapter(number)];
    final exposure = ((savings + _baseDamage[at.index]) * _severity[kind]!)
        .round();
    final defended = (exposure * protection(kind, at)).round();
    final remaining = exposure - defended;
    final insuredShare = insured ? (remaining * .5).round() : 0;
    if (insured && remaining > 0) claims++;
    final afterInsurance = remaining - insuredShare;
    final performance = onTime == parcels
        ? -(afterInsurance * .2).round()
        : onTime * 2 < parcels
        ? (afterInsurance * .2).round()
        : 0;
    final total = afterInsurance + performance;
    final wrecked = kind == TrialHazardKind.rain || kind == TrialHazardKind.heat
        ? 0
        : (vans * _severity[kind]! * (1 - protection(kind, at) * 1.5)).ceil();
    final vansLost = math.min(vans, math.max(0, wrecked));
    vans -= vansLost;
    final borrowed = math.max(0, total - savings);
    savings = math.max(0, savings - total);
    debt += borrowed;
    final recoveryLevels = protection(kind, at) > 0 ? 5 : 0;
    recovery = math.max(recovery, recoveryLevels);
    return CareerLoss(
      kind: kind,
      exposure: exposure,
      defended: defended,
      insured: insuredShare,
      performance: performance,
      vansLost: vansLost,
      borrowed: borrowed,
      recoveryLevels: recoveryLevels,
    );
  }

  /// Whether a rewarded video can still be watched on [day] (yyyy-mm-dd).
  bool canWatchAd(String day) => adDay != day || adsWatched < adsPerDay;

  /// Counts a rewarded video watched on [day].
  void watchAd(String day) {
    if (adDay != day) {
      adDay = day;
      adsWatched = 0;
    }
    adsWatched++;
  }

  /// Gives back half of [loss] after a rewarded video, repaying debt first.
  int refund(CareerLoss loss) {
    var back = loss.total ~/ 2;
    final amount = back;
    final repaid = math.min(debt, back);
    debt -= repaid;
    back -= repaid;
    savings += back;
    return amount;
  }

  /// Adds half the delivery pay of [payout] again after a rewarded video.
  int boostPayout(CareerPayout payout) {
    final extra = (payout.deliveries * adBoost).round();
    savings += extra;
    return extra;
  }
}

enum GoalBlock { owned, order, levels, reputation, money }
