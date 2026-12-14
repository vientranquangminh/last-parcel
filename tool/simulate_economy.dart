import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_template/features/delivery/data/model/daily_offers.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/model/garage.dart';
import 'package:flutter_template/features/delivery/data/model/prototype_day.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';

enum Strategy { random, nearest, deadline }

DeliveryPlan choose(
  DailyOffers daily,
  DeliveryVehicle vehicle,
  Strategy strategy,
  Random random,
) {
  final remaining = daily.orders.toList()..shuffle(random);
  final selected = <DeliveryOrder>[];
  final graph = daily.graph;
  double distance(DeliveryOrder order) {
    final start = selected.isEmpty
        ? graph.depot.id
        : selected.last.destinationNodeId;
    final path = graph.shortestPath(
      start,
      order.destinationNodeId,
      vehicleSpeedKph: vehicle.speedKph,
      vehicleTag: vehicle.tag,
    );
    return path?.fold<double>(0, (sum, edge) => sum + edge.distanceMeters) ??
        double.infinity;
  }

  DeliveryPlan preview() => planDelivery(
    graph: graph,
    vehicle: vehicle,
    orders: selected,
    shiftMinutes: prototypeShiftMinutes,
    pair: daily.pair,
  );
  var load = 0;
  while (remaining.isNotEmpty && load < vehicle.capacity) {
    switch (strategy) {
      case Strategy.nearest:
        final distances = {
          for (final order in remaining) order: distance(order),
        };
        remaining.sort((a, b) => distances[a]!.compareTo(distances[b]!));
      case Strategy.deadline:
        remaining.sort(
          (a, b) => a.deadlineMinutes.compareTo(b.deadlineMinutes),
        );
      case Strategy.random:
        break;
    }
    final order = remaining.removeAt(0);
    if (load + order.size > vehicle.capacity) continue;
    final before = selected.isEmpty ? 0 : preview().profit;
    selected.add(order);
    final after = preview();
    if (after.canDispatch && after.profit > before) {
      load += order.size;
    } else {
      selected.removeLast();
    }
  }
  return preview();
}

String median(List<int> values) {
  if (values.isEmpty) return 'n/a';
  values.sort();
  return ((values[(values.length - 1) ~/ 2] + values[values.length ~/ 2]) / 2)
      .toStringAsFixed(1);
}

void main(List<String> args) {
  final runs = args.isEmpty ? 1000 : int.parse(args.single);
  if (runs < 1) throw ArgumentError.value(runs);
  final graph = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  for (final strategy in Strategy.values) {
    final profits = <int>[], scooters = <int>[], vans = <int>[];
    var delivered = 0, onTime = 0, impossible = 0;
    for (var seed = 0; seed < runs; seed++) {
      final random = Random(seed);
      var garage = const Garage.initial();
      var coins = prototypeStartingCoins, punctual = 0;
      for (var day = 1; day <= 30; day++) {
        for (final target in [FleetVehicle.scooter, FleetVehicle.van]) {
          if (!garage.owned.contains(target) && coins >= target.price) {
            garage = garage.select(target);
            coins -= target.price;
            (target == FleetVehicle.scooter ? scooters : vans).add(day);
          }
        }
        final daily = generateDay(
          graph,
          day,
          seed: seed,
          onTime: punctual,
          capacity: garage.maxCapacity,
        );
        var plan = choose(daily, garage.vehicle, strategy, random);
        if (!plan.canDispatch || plan.profit <= 0) {
          plan = choose(daily, prototypeBicycle, strategy, random);
        }
        if (!plan.canDispatch || plan.profit <= 0) {
          impossible++;
          continue;
        }
        coins += plan.profit;
        profits.add(plan.profit);
        delivered += plan.stops.length;
        punctual += plan.onTimeCount;
      }
      onTime += punctual;
    }
    stdout.writeln(
      '${strategy.name} runs=$runs impossible=$impossible medianProfit=${median(profits)} onTime=${(100 * onTime / max(1, delivered)).toStringAsFixed(1)}% scooterDay=${median(scooters)} (${scooters.length}) vanDay=${median(vans)} (${vans.length})',
    );
    if (impossible > 0) exitCode = 1;
  }
}
