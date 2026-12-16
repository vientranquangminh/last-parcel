import 'dart:math' as math;

import 'package:flutter_template/features/delivery/data/model/career.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_trial.dart';
import 'package:flutter_template/features/delivery/data/model/trial_campaign.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void drive(TrialRun run, TrialRoute route) {
    run.dispatch();
    while (!run.atDepot && !run.finished) {
      if (run.fork != null) run.selectRoute(route);
      run.advance(.25);
    }
    run.advance(4);
  }

  test(
    'every generated stage has a verified solution and rejects deadline order',
    () {
      final maps = <String>{};
      for (var number = 10; number <= TrialCampaign.levelCount; number++) {
        final level = TrialCampaign.level(number);
        final difficulty = TrialCampaign.difficulty(number);
        expect(level.parcels.length, 3 + difficulty, reason: 'level $number');
        expect(level.gate != null, difficulty >= 2);
        expect(level.requiresEveryParcel, isTrue);
        expect(
          level.points.keys.every((id) => level.districtOf(id) == 0),
          isTrue,
        );
        expect(identical(level, TrialCampaign.level(number)), isTrue);
        expect(maps.add('${level.points}${level.streets}'), isTrue);

        final solved = TrialRun(level);
        for (final trip in TrialCampaign.verifiedTrips(number)) {
          for (final place in trip) {
            solved.choose(
              level.parcels.firstWhere((parcel) => parcel.place == place),
            );
          }
          drive(solved, TrialRoute.detour);
        }
        expect(solved.stars, 3, reason: 'verified route for level $number');

        for (final choice in TrialRoute.values) {
          final sorted = TrialRun(level);
          while (!sorted.finished) {
            final available =
                level.parcels
                    .where(
                      (parcel) =>
                          sorted.arrivalOf(parcel) == null &&
                          sorted.now >= parcel.pickupAt,
                    )
                    .toList()
                  ..sort((a, b) => a.deadline.compareTo(b.deadline));
            if (available.isEmpty) {
              expect(sorted.started, isTrue);
              sorted.advance(1);
            } else {
              for (final parcel in available.take(sorted.capacity)) {
                sorted.choose(parcel);
              }
              drive(sorted, choice);
            }
          }
          expect(
            sorted.stars,
            0,
            reason: 'deadline order on level $number, $choice',
          );
        }
      }
      expect(maps, hasLength(TrialCampaign.levelCount - 9));
    },
  );

  test('planning traces both selected stops and revises only when selection changes', () {
    final level = TrialCampaign.level(7);
    final [pier, market] = level.parcels;
    final run = TrialRun(level)..choose(market);
    final before = run.routeRevision;
    expect(run.trail.last.to, market.id);
    run.choose(pier);
    expect(run.routeRevision, before + 1);
    expect(run.trail.first.to, market.id);
    expect(run.trail.last.to, pier.id);
    run
      ..dispatch()
      ..advance(.75);
    expect(run.routeRevision, before + 1);
  });

  test('generated lots clear every road and stay within the island', () {
    for (var number = 10; number <= TrialCampaign.levelCount; number++) {
      final level = TrialCampaign.level(number);
      final island = level.islands.single;
      for (final site in [...level.buildings.values, level.depotSite!]) {
        expect((site.x - island.x).abs() + 1.5, lessThan(island.width / 2));
        expect((site.y - island.y).abs() + 1.5, lessThan(island.height / 2));
        for (final street in level.streets) {
          final a = level.points[street.from]!;
          final b = level.points[street.to]!;
          final x =
              site.x - site.x.clamp(math.min(a.x, b.x), math.max(a.x, b.x));
          final y =
              site.y - site.y.clamp(math.min(a.y, b.y), math.max(a.y, b.y));
          expect(
            math.sqrt(x * x + y * y),
            greaterThanOrEqualTo(3.0),
            reason: 'level $number, lot $site, street $street',
          );
        }
      }
    }
  });

  test('every level has a reachable speed medal inside its clock', () {
    for (var number = 1; number <= TrialCampaign.levelCount; number++) {
      final par = TrialCampaign.parSeconds(number);
      final level = TrialCampaign.level(number);
      expect(par, isNotNull, reason: 'level $number');
      expect(par, lessThan(level.seconds), reason: 'level $number');
      expect(par, greaterThan(0), reason: 'level $number');
    }
    expect(TrialCampaign.parSeconds(1), 7);
  });

  void expectPerfectRehearsal(DeliveryTrial level) {
    final context =
        '${level.number} / ${level.vehicle.name} / '
        '${level.hazard?.kind.name} / protected: ${level.hazard?.protected}';
    final run = TrialRun(level);
    for (final trip in TrialCampaign.solutionFor(level)) {
      final parcels = [
        for (final place in trip)
          level.parcels.firstWhere((parcel) => parcel.place == place),
      ];
      final ready = parcels.map((parcel) => parcel.pickupAt).reduce(math.max);
      if (ready > run.now) run.advance(ready - run.now);
      expect(run.atDepot, isTrue, reason: context);
      for (final parcel in parcels) {
        expect(
          run.canChoose(parcel),
          isTrue,
          reason: '$context / ${parcel.id}',
        );
        run.choose(parcel);
      }
      run.dispatch();
      while (!run.atDepot && !run.finished) {
        if (run.fork != null) run.selectRoute(TrialRoute.detour);
        run.advance(.032);
      }
      run.advance(4);
    }
    expect(run.finished, isTrue, reason: context);
    for (final parcel in level.parcels) {
      expect(
        run.arrivalOf(parcel)?.onTime(parcel),
        isTrue,
        reason:
            '$context / ${parcel.id}: '
            '${run.arrivalOf(parcel)?.time} due ${parcel.deadline}',
      );
    }
    expect(run.stars, 3, reason: context);
    expect(
      level.starsFor(level.parcels.length - 1),
      lessThan(3),
      reason: context,
    );
  }

  test('level 6 with the rented scooter requires all five orders for gold', () {
    final level = Career(seed: 3).levelFor(6);
    expect(level.vehicle, TrialVehicle.rentedScooter);
    expect(level.goals, [5, 5, 5]);
    expect(
      [for (var count = 0; count <= 5; count++) level.starsFor(count)],
      [0, 0, 0, 0, 0, 3],
    );
    expectPerfectRehearsal(level);
  });

  test('early levels and procedural scooter runs reject deadline-first', () {
    for (final number in [
      for (var number = 2; number <= 6; number++) number,
      for (var number = 10; number <= TrialCampaign.levelCount; number++)
        number,
    ]) {
      for (final vehicle in TrialVehicle.values) {
        if (number > TrialCampaign.authoredCount && vehicle.capacity > 2) {
          continue;
        }
        final level = TrialCampaign.forVehicle(
          TrialCampaign.level(number),
          vehicle,
        );
        for (final route in TrialRoute.values) {
          for (final fill in [false, true]) {
            for (final reload in [0.0, 4.0]) {
              final run = TrialRun(level);
              while (!run.finished) {
                final remaining =
                    level.parcels
                        .where(
                          (parcel) =>
                              run.arrivalOf(parcel) == null &&
                              parcel.pickupAt <= run.now,
                        )
                        .toList()
                      ..sort((a, b) => a.deadline.compareTo(b.deadline));
                for (final parcel in fill ? remaining : remaining.take(1)) {
                  run.choose(parcel);
                }
                if (run.cargo.isEmpty) {
                  expect(run.started, isTrue);
                  run.advance(1);
                  continue;
                }
                run.dispatch();
                while (!run.finished && !run.atDepot) {
                  if (run.fork != null) run.selectRoute(route);
                  run.advance(.032);
                }
                run.advance(reload);
              }
              expect(
                run.stars,
                0,
                reason:
                    'level $number, $vehicle, $route, fill=$fill, reload=$reload',
              );
            }
          }
        }
      }
    }
  });

  test('every Career level has a perfect solution for all vehicles', () {
    for (var number = 1; number <= TrialCampaign.levelCount; number++) {
      final base = TrialCampaign.level(number);
      for (final vehicle in TrialVehicle.values) {
        final level = TrialCampaign.forVehicle(base, vehicle);
        expect(level.vehicle, vehicle);
        expect(level.goals, base.goals, reason: 'level $number, $vehicle');
        expectPerfectRehearsal(level);
      }
    }
  });

  test(
    'every story disaster has a perfect solution with or without defenses',
    () {
      for (final disaster in Career.disasters) {
        for (final kind in disaster.odds.keys) {
          for (final vehicle in TrialVehicle.values) {
            for (final shield in [false, true]) {
              final level = TrialCampaign.withHazard(
                disaster.level,
                kind,
                vehicle: vehicle,
                protected: shield,
              );
              expect(level.hazard?.kind, kind);
              expectPerfectRehearsal(level);
            }
          }
        }
      }
    },
  );

  test(
    'the first 20 Company levels have perfect solutions, including disasters',
    () {
      for (var number = 181; number <= 200; number++) {
        final disaster = Career.disasterOn(number);
        for (final vehicle in TrialVehicle.values) {
          expectPerfectRehearsal(
            TrialCampaign.forVehicle(TrialCampaign.level(number), vehicle),
          );
          for (final kind in disaster?.odds.keys ?? const <TrialHazardKind>[]) {
            expectPerfectRehearsal(
              TrialCampaign.withHazard(number, kind, vehicle: vehicle),
            );
          }
        }
      }
    },
  );
}
