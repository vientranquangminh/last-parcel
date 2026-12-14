import 'dart:convert';
import 'dart:io';

import 'package:flutter_template/features/delivery/data/model/garage.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/model/rush_shift.dart';

typedef Bot = RushShift Function(RushShift shift);

/// Plays every rush level with simple strategies and prints their scores.
void main() {
  final graphs = {
    for (final (map, file) in [
      (RushMap.homeTown, 'residential'),
      (RushMap.harbor, 'harbor'),
      (RushMap.oldTown, 'old_town'),
    ])
      map: RoadGraph.fromJson(
        jsonDecode(
          File('assets/delivery/${file}_graph.json').readAsStringSync(),
        ) as Map<String, dynamic>,
      ),
  };
  final bots = <String, Bot>{
    'idle': (shift) => shift,
    'all': (shift) {
      for (final offer in shift.offers) {
        shift = shift.accept(offer.order.id);
      }
      return shift.dispatch();
    },
    'smart': (shift) {
      for (final offer in shift.offers) {
        if (shift.waiting.length + shift.loaded.length < 3) {
          shift = shift.accept(offer.order.id);
        }
      }
      if (shift.loaded.length >= 2 ||
          (shift.loaded.isNotEmpty && shift.waiting.isEmpty)) {
        shift = shift.dispatch();
      }
      final from = shift.edge?.edge.to ?? shift.node;
      double distance(RushParcel parcel) =>
          (shift.graph.shortestPath(
                    from,
                    parcel.order.destinationNodeId,
                    vehicleSpeedKph: shift.vehicle.speedKph,
                    vehicleTag: shift.vehicle.tag,
                  ) ??
                  const <RoadEdge>[])
              .fold(0.0, (total, edge) => total + edge.distanceMeters);
      if (shift.loaded.length > 1) {
        final nearest = shift.loaded.reduce(
          (a, b) => distance(a) <= distance(b) ? a : b,
        );
        shift = shift.prioritize(nearest.order.id);
      }
      return shift;
    },
  };
  var failed = false;
  for (final level in RushLevel.all) {
    final scores = <String, int>{};
    for (final MapEntry(key: name, value: bot) in bots.entries) {
      var shift = RushShift.start(
        level,
        graphs[level.map]!,
        FleetVehicle.scooter.spec,
      );
      while (!shift.isOver) {
        shift = bot(shift).advance(.25);
      }
      scores[name] = shift.score;
      final late = shift.delivered.where((d) => !d.stop.isOnTime).length;
      stdout.writeln(
        '${level.id} $name score=${shift.score} stars=${shift.stars} '
        'offers=${shift.schedule.parcels.length} '
        'delivered=${shift.delivered.length} late=$late '
        'missed=${shift.missed} owed=${shift.undelivered.length} '
        'cost=${shift.cost} blocks=${shift.schedule.roadblocks.length}',
      );
    }
    if (scores['smart']! < level.stars.first ||
        scores['smart']! >= level.stars.last ||
        scores['idle']! >= level.stars.first) {
      failed = true;
      stdout.writeln('${level.id}: star goals do not fit the bots.');
    }
  }
  if (failed) exitCode = 1;
}
