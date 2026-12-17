import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_template/features/delivery/data/model/career.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_trial.dart';
import 'package:flutter_template/features/delivery/data/model/trial_campaign.dart';

enum Strategy { growth, defense, balanced, balancedAds }

/// The outcome of one simulated career.
class CareerRun {
  CareerRun(this.strategy);

  final Strategy strategy;
  int played = 0;
  int debts = 0;
  int maxDebt = 0;
  int breakdowns = 0;
  int adsWatched = 0;
  bool retired = false;
  final stageEnds = <int>[];
  final savingsAt = <int>[];
}

const _levelsPerDay = 12;
const _limit = 1200;

/// Plays the story with [strategy] and a fixed player skill.
CareerRun simulate(Strategy strategy) {
  final run = CareerRun(strategy);
  final career = Career(seed: 3);
  final stars = <int, int>{};
  final medals = <int>{};
  final random = math.Random(11);
  var cleared = 0;
  var lastStage = 0;

  int totalStars() => stars.values.fold(0, (total, value) => total + value);

  void spend(int level) {
    for (final vehicle in career.repairBills.keys.toList()) {
      final bill = career.repairBills[vehicle]!;
      // Leave some working cash for insurance and other unexpected costs.
      if (career.savings >= bill * 2) career.repairVehicle(vehicle);
    }
    while (true) {
      final goal = career.nextGoal;
      if (goal == null) return;
      if (strategy == Strategy.growth) {
        while (career.savings - career.vanPrice >= 0 &&
            career.canBuyVan &&
            career.savings - career.vanPrice > goal.cost * .2) {
          career.buyVan();
        }
      }
      if (strategy == Strategy.defense) {
        for (final kind in TrialHazardKind.values) {
          while (career.canDefend(kind)) {
            career.defend(kind);
          }
        }
        if (career.stage != CareerStage.courier) career.insured = true;
      }
      if (strategy == Strategy.balanced || strategy == Strategy.balancedAds) {
        if (Career.hintAfter(level) case final disaster?
            when !career.faced.containsKey(disaster.level) &&
                !career.spared.contains(disaster.level)) {
          final likely = disaster.rumoured;
          final wanted = career.stage.index >= CareerStage.crisis.index ? 2 : 1;
          if (career.defenseOf(likely) < wanted) career.defend(likely);
        }
        if (career.stage.index >= CareerStage.carrier.index) {
          career.insured = true;
        }
        if (career.canBuyVan &&
            career.savings - career.vanPrice > goal.cost &&
            career.vans < 5) {
          career.buyVan();
        }
      }
      if (!career.buy(goal, stars: totalStars(), cleared: cleared)) return;
    }
  }

  ({int onTime, int parcels}) play(int number) {
    final level = career.levelFor(number);
    final parcels = level.parcels.length;
    final roll = random.nextDouble();
    final onTime = roll < .6
        ? parcels
        : roll < .9
        ? parcels - 1
        : math.max(0, parcels - 2);
    return (onTime: onTime, parcels: parcels);
  }

  void settle(int number, int onTime, int parcels, {required bool replay}) {
    run.played++;
    final level = career.levelFor(number);
    final earned = level.starsFor(onTime);
    final before = stars[number] ?? 0;
    final medal =
        onTime == parcels && random.nextDouble() < .3 && medals.add(number);
    stars[number] = math.max(before, earned);
    final payout = career.settle(
      number: number,
      onTime: onTime,
      newStars: math.max(0, earned - before),
      newMedal: medal,
      replay: replay,
    );
    final debtBefore = career.debt;
    final loss = career.strike(
      number: number,
      onTime: onTime,
      parcels: parcels,
    );
    final setback = earned > 0 && before == 0
        ? career.applyFleetSetback(number, level.vehicle)
        : null;
    if (setback != null) run.breakdowns++;
    final day = 'd${run.played ~/ _levelsPerDay}';
    if (strategy == Strategy.balancedAds && career.canWatchAd(day)) {
      final boost = (payout.deliveries * Career.adBoost).round();
      final refund = (loss?.total ?? 0) ~/ 2;
      final repair = (setback?.repairCost ?? 0) ~/ 2;
      if (repair > boost && repair >= refund) {
        career.discountRepair(setback!.vehicle);
      } else if (refund > boost) {
        career.refund(loss!);
      } else if (boost > 0) {
        career.boostPayout(payout);
      }
      if (math.max(boost, math.max(refund, repair)) > 0) {
        career.watchAd(day);
        run.adsWatched++;
      }
    }
    if (career.debt > debtBefore) run.debts++;
    run.maxDebt = math.max(run.maxDebt, career.debt);
  }

  while (!career.retired && run.played < _limit) {
    spend(cleared);
    if (career.retired) break;
    final open = math.min(career.lastOpenLevel, TrialCampaign.levelCount);
    if (cleared < open) {
      final number = cleared + 1;
      var result = play(number);
      var tries = 0;
      while (career.levelFor(number).starsFor(result.onTime) == 0 &&
          tries < 5) {
        settle(number, result.onTime, result.parcels, replay: false);
        result = play(number);
        tries++;
      }
      settle(number, result.onTime, result.parcels, replay: false);
      cleared = number;
    } else {
      final first = TrialCampaign.firstLevel(career.stage.index);
      final number = [for (var level = first; level <= cleared; level++) level]
          .reduce((a, b) => (stars[a] ?? 0) <= (stars[b] ?? 0) ? a : b);
      final parcels = career.levelFor(number).parcels.length;
      settle(number, parcels, parcels, replay: true);
    }
    if (career.stage.index != lastStage) {
      lastStage = career.stage.index;
      run.stageEnds.add(run.played);
      run.savingsAt.add(career.savings);
    }
  }
  run.retired = career.retired;
  return run;
}

void main() {
  final runs = {
    for (final strategy in Strategy.values) strategy: simulate(strategy),
  };
  for (final run in runs.values) {
    stdout.writeln(
      '${run.strategy.name.padRight(12)} played ${run.played.toString().padLeft(4)}'
      '  stages ${run.stageEnds}  debts ${run.debts}  max debt ${run.maxDebt}'
      '  breakdowns ${run.breakdowns}  ads ${run.adsWatched}  retired ${run.retired}  savings ${run.savingsAt}',
    );
  }
  final balanced = runs[Strategy.balanced]!;
  final failures = <String>[
    for (final run in runs.values)
      if (!run.retired) '${run.strategy.name} never retired',
    if (runs[Strategy.growth]!.played <= balanced.played)
      'growth finished no later than balanced',
    if (runs[Strategy.growth]!.debts == 0) 'growth never fell into debt',
    if (runs[Strategy.defense]!.played <= balanced.played)
      'defense finished no later than balanced',
    if (runs[Strategy.balancedAds]!.played > balanced.played)
      'watching videos slowed the career',
    if (runs[Strategy.balancedAds]!.played < balanced.played * .85)
      'videos give more than a 15% lead',
  ];
  for (final failure in failures) {
    stderr.writeln('FAIL: $failure');
  }
  exit(failures.isEmpty ? 0 : 1);
}
