import 'package:flutter_template/features/delivery/data/model/career.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_trial.dart';
import 'package:flutter_template/features/delivery/data/model/trial_campaign.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fleet setbacks persist and allow recovery from the rental', () {
    final career = Career(savings: 4)..goals.add(LifeGoal.scooter);
    final setback = career.applyFleetSetback(12, TrialVehicle.scooter)!;
    expect(setback.towCost, 18);
    expect(career.debt, 14);
    expect(career.vehicle, TrialVehicle.rentedScooter);
    final saved = Career.fromJson(career.toJson());
    expect(saved.repairBills[TrialVehicle.scooter], 45);
    expect(saved.applyFleetSetback(12, TrialVehicle.scooter), isNull);
    expect(saved.repairVehicle(TrialVehicle.scooter), isFalse);
    expect(saved.sellDamagedVehicle(TrialVehicle.scooter), isTrue);
    expect(saved.debt, 0);
    expect(saved.savings, 19);
    expect(saved.replaceVehicle(TrialVehicle.scooter), isFalse);
    saved.savings = 100;
    expect(saved.replaceVehicle(TrialVehicle.scooter), isTrue);
    expect(saved.vehicle, TrialVehicle.scooter);
    expect(saved.applyFleetSetback(12, TrialVehicle.scooter), isNull);
  });

  test('a career survives a save round trip', () {
    final career =
        Career(seed: 9, savings: 340, debt: 20, vans: 2, insured: true)
          ..defenses[TrialHazardKind.flood] = 2
          ..goals.addAll([LifeGoal.scooter, LifeGoal.ring])
          ..faced[14] = TrialHazardKind.rain
          ..seen.add('intro');
    final copy = Career.fromJson(career.toJson());
    expect(copy.toJson(), career.toJson());
    expect(copy.stage, CareerStage.courier);
    expect(copy.nextGoal, LifeGoal.wedding);
  });

  test(
    'goals are bought in order and the last one needs the stage cleared',
    () {
      final career = Career(savings: 5000);
      expect(
        career.blockOf(LifeGoal.ring, stars: 0, cleared: 0),
        GoalBlock.order,
      );
      expect(career.buy(LifeGoal.scooter, stars: 0, cleared: 0), isTrue);
      expect(career.buy(LifeGoal.ring, stars: 0, cleared: 0), isTrue);
      expect(
        career.blockOf(LifeGoal.wedding, stars: 90, cleared: 20),
        GoalBlock.levels,
      );
      expect(
        career.blockOf(LifeGoal.wedding, stars: 10, cleared: 30),
        GoalBlock.reputation,
      );
      expect(career.buy(LifeGoal.wedding, stars: 90, cleared: 30), isTrue);
      expect(career.stage, CareerStage.shop);
      expect(career.lastOpenLevel, 65);
      expect(career.age, 27);
    },
  );

  test('pay grows with stars, replays pay less and debt takes half', () {
    final career = Career();
    final first = career.settle(
      number: 3,
      onTime: 3,
      newStars: 3,
      newMedal: true,
      replay: false,
    );
    expect(first.deliveries, 30);
    expect(first.bonus, 90);
    final replay = career.settle(
      number: 3,
      onTime: 3,
      newStars: 0,
      newMedal: false,
      replay: true,
    );
    expect(replay.deliveries, 9);
    career
      ..debt = 100
      ..savings = 0;
    final repaying = career.settle(
      number: 4,
      onTime: 2,
      newStars: 0,
      newMedal: false,
      replay: false,
    );
    expect(repaying.repaid, 10);
    expect(career.debt, 90);
    expect(career.savings, 10);
  });

  test('defenses and insurance shrink a disaster loss and keep vans', () {
    Career shop() =>
        Career(savings: 2000, vans: 4)
          ..goals.addAll(LifeGoal.of(CareerStage.courier));
    final bare = shop();
    final hit = bare.strike(number: 44, onTime: 2, parcels: 4)!;
    final kind = hit.kind;
    expect(hit.exposure, greaterThan(0));
    expect(hit.defended, 0);

    final ready = shop()
      ..defenses[kind] = 2
      ..insured = true;
    final shielded = ready.strike(number: 44, onTime: 4, parcels: 4)!;
    expect(shielded.kind, kind);
    expect(shielded.total, lessThan(hit.total * .4));
    expect(shielded.recoveryLevels, 5);
    expect(ready.vans, greaterThanOrEqualTo(bare.vans));
    expect(ready.strike(number: 44, onTime: 4, parcels: 4), isNull);
  });

  test('a disaster bigger than savings becomes debt', () {
    final career = Career(seed: 2, savings: 10)
      ..goals.addAll([
        ...LifeGoal.of(CareerStage.courier),
        ...LifeGoal.of(CareerStage.shop),
        ...LifeGoal.of(CareerStage.carrier),
      ]);
    final loss = career.strike(number: 108, onTime: 1, parcels: 5)!;
    expect(loss.kind, TrialHazardKind.quake);
    expect(loss.borrowed, greaterThan(0));
    expect(career.savings, 0);
    expect(career.debt, loss.borrowed);
    career.refund(loss);
    expect(career.debt, lessThan(loss.borrowed));
  });

  test(
    'rumours start three levels ahead and the save fixes whether it strikes',
    () {
      expect(Career.hintAfter(11)?.level, 14);
      expect(Career.hintAfter(9), isNull);
      final disaster = Career.disasterOn(44)!;
      final career = Career(seed: 5);
      expect(career.strikeOf(disaster), career.strikeOf(disaster));
      final kinds = {
        for (var seed = 1; seed <= 60; seed++)
          Career(seed: seed).strikeOf(disaster),
      };
      expect(kinds, contains(isNull));
      expect(kinds.whereType<TrialHazardKind>(), isNotEmpty);
      expect(
        disaster.odds.keys,
        containsAll(kinds.whereType<TrialHazardKind>()),
      );
      expect(Career.disasterOn(188), isNotNull);
    },
  );

  test('rewarded videos are capped at three a day', () {
    final career = Career();
    for (var index = 0; index < Career.adsPerDay; index++) {
      expect(career.canWatchAd('2026-12-15'), isTrue);
      career.watchAd('2026-12-15');
    }
    expect(career.canWatchAd('2026-12-15'), isFalse);
    expect(career.canWatchAd('2026-12-16'), isTrue);
  });

  test('every story disaster level stays winnable under each forecast', () {
    for (final disaster in Career.disasters) {
      for (final kind in disaster.odds.keys) {
        for (final protected in [false, true]) {
          final level = TrialCampaign.withHazard(
            disaster.level,
            kind,
            protected: protected,
          );
          expect(level.hazard?.kind, kind);
          expect(level.goals.first, greaterThanOrEqualTo(1));
          expect(
            level.goals.last,
            lessThanOrEqualTo(level.parcels.length),
            reason: '${disaster.level} $kind',
          );
          if (kind == TrialHazardKind.rain) {
            expect(level.hazard!.soakAfter, isNotNull);
          }
        }
      }
    }
  });

  test('rain soaks a parcel carried past its dry window', () {
    final level = TrialCampaign.withHazard(14, TrialHazardKind.rain);
    final run = TrialRun(level);
    for (final parcel in level.parcels.take(2)) {
      run.choose(parcel);
    }
    run.dispatch();
    expect(run.dryFor(level.parcels.first), level.hazard!.soakAfter);
    run.advance(level.hazard!.soakAfter! + 1.0);
    expect(run.dryFor(level.parcels.first), 0);
    final wrapped = TrialRun(
      TrialCampaign.withHazard(14, TrialHazardKind.rain, protected: true),
    );
    expect(wrapped.dryFor(level.parcels.first), isNull);
  });
}
