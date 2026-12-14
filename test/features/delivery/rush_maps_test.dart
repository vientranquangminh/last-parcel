import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_template/common/extensions/build_context_ext.dart';
import 'package:flutter_template/features/delivery/data/model/garage.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/model/rush_shift.dart';
import 'package:flutter_template/features/delivery/presentation/widget/delivery_map.dart';
import 'package:flutter_template/generated/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final graphs = {
    for (final name in ['harbor', 'old_town'])
      name: RoadGraph.fromJson(
        jsonDecode(
          File('assets/delivery/${name}_graph.json').readAsStringSync(),
        ) as Map<String, dynamic>,
      ),
  };
  final vehicle = FleetVehicle.scooter.spec;

  for (final MapEntry(key: name, value: graph) in graphs.entries) {
    group(name, () {
      final deliveries = graph.nodes.values.where(
        (node) => node.kind == RoadNodeKind.delivery,
      );

      test('every address is reachable and has a landmark', () {
        for (final node in deliveries) {
          expect(deliveryLandmark(node.id), isNotNull, reason: node.id);
          for (final (from, to) in [
            (graph.depot.id, node.id),
            (node.id, graph.depot.id),
          ]) {
            expect(
              graph.shortestPath(
                from,
                to,
                vehicleSpeedKph: vehicle.speedKph,
                vehicleTag: vehicle.tag,
              ),
              isNotNull,
            );
          }
        }
      });

      test('the 3D layout places every node and has a lot per landmark', () {
        final layout = graph.layout!.json;
        final positions = layout['positions'] as Map<String, dynamic>;
        expect(positions.keys.toSet(), graph.nodes.keys.toSet());
        final islands = (layout['islands'] as List)
            .cast<Map<String, dynamic>>();
        final lots = [
          for (final island in islands)
            ...(island['lots'] as List).cast<List>(),
        ];
        expect(lots.length, greaterThanOrEqualTo(deliveries.length));
        for (final island in islands) {
          final center = (island['center'] as List).cast<num>();
          final size = (island['size'] as List).cast<num>();
          for (final lot in (island['lots'] as List).cast<List>()) {
            final at = lot.cast<num>();
            expect(
              (at[0] - center[0]).abs() + 1.5 <= size[0] / 2 + .01 &&
                  (at[1] - center[1]).abs() + 1.4 <= size[1] / 2 + .01,
              isTrue,
              reason: '$name lot $at sits on its island',
            );
          }
        }
        for (var a = 0; a < lots.length; a++) {
          for (var b = a + 1; b < lots.length; b++) {
            final first = lots[a].cast<num>();
            final second = lots[b].cast<num>();
            expect(
              math.max(
                (first[0] - second[0]).abs() - 3,
                (first[1] - second[1]).abs() - 2.85,
              ),
              greaterThanOrEqualTo(0),
              reason: '$name lots $first and $second overlap',
            );
          }
        }
      });

      testWidgets('every address has its own name', (tester) async {
        late BuildContext context;
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (built) {
                context = built;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        final names = [
          for (final node in deliveries) deliveryStopName(context, node.id),
        ];
        expect(names.toSet(), hasLength(names.length));
        expect(names, isNot(contains(context.localization.deliveryMarket)));
      });
    });
  }

  test('the tour moves to a different city after every shift', () {
    expect(RushLevel.tour, unorderedEquals(RushLevel.all));
    expect(RushLevel.tour[1].map, RushMap.harbor);
    expect(RushLevel.tour[2].map, RushMap.oldTown);
    for (final level in RushLevel.tour.take(RushLevel.tour.length - 1)) {
      expect(level.nextInTour!.map, isNot(level.map));
    }
  });
}
