import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../common/utils/game_diagnostics.dart';
import '../../../../gen/assets.gen.dart';
import '../model/garage.dart';
import '../model/road_graph.dart';
import '../model/rush_shift.dart';
import 'delivery_day_notifier.dart';

/// The rush mode's level records and the shift being played.
class RushState extends Equatable {
  RushState({
    required Map<RushMap, RoadGraph> graphs,
    Map<String, int> best = const {},
    Set<String> legacyUnlocks = const {},
    this.shift,
    this.paused = false,
    this.improved = false,
  }) : graphs = Map.unmodifiable(graphs),
       best = Map.unmodifiable(best),
       legacyUnlocks = Set.unmodifiable(legacyUnlocks);

  final Map<RushMap, RoadGraph> graphs;
  final Map<String, int> best;
  final Set<String> legacyUnlocks;
  final RushShift? shift;
  final bool paused;
  final bool improved;

  static const vehicle = FleetVehicle.scooter;
  static const minutesPerSecond = .5;

  /// Returns the stars won so far on [level].
  int starsOf(RushLevel level) =>
      best[level.id] == null ? 0 : level.starsFor(best[level.id]!);

  /// Whether [level] can be played: the first, or after a star on the one before.
  bool isOpen(RushLevel level) {
    final index = RushLevel.tour.indexOf(level);
    if (index < 0) return false;
    return index == 0 ||
        starsOf(level) > 0 ||
        starsOf(RushLevel.tour[index - 1]) > 0 ||
        legacyUnlocks.contains(level.id);
  }

  /// Returns a copy with the given fields replaced.
  RushState copyWith({
    Map<String, int>? best,
    RushShift? shift,
    bool clearShift = false,
    bool? paused,
    bool? improved,
  }) => RushState(
    graphs: graphs,
    best: best ?? this.best,
    legacyUnlocks: legacyUnlocks,
    shift: clearShift ? null : shift ?? this.shift,
    paused: paused ?? this.paused,
    improved: improved ?? this.improved,
  );

  @override
  List<Object?> get props => [best, legacyUnlocks, shift, paused, improved];
}

final rushGraphProvider = FutureProvider.family<RoadGraph, RushMap>((
  ref,
  map,
) async {
  final raw = await rootBundle.loadString(switch (map) {
    RushMap.homeTown => Assets.delivery.residentialGraph,
    RushMap.harbor => Assets.delivery.harborGraph,
    RushMap.oldTown => Assets.delivery.oldTownGraph,
  });
  return RoadGraph.fromJson(jsonDecode(raw) as Map<String, dynamic>);
});

final rushProvider = AsyncNotifierProvider<RushNotifier, RushState>(
  RushNotifier.new,
);

/// Runs real-time rush shifts and keeps each level's best score.
class RushNotifier extends AsyncNotifier<RushState> {
  static const bestPrefix = 'rush_best_';
  static const _legacyUnlocksKey = 'rush_legacy_unlocks';

  @override
  Future<RushState> build() async {
    final graphs = {
      RushMap.homeTown: await ref.watch(residentialRoadGraphProvider.future),
      for (final map in [RushMap.harbor, RushMap.oldTown])
        map: await ref.watch(rushGraphProvider(map).future),
    };
    final settings = await SharedPreferences.getInstance();
    final best = {
      for (final level in RushLevel.all)
        level.id: ?settings.getInt('$bestPrefix${level.id}'),
    };
    var legacyUnlocks = settings.getStringList(_legacyUnlocksKey);
    if (legacyUnlocks == null) {
      legacyUnlocks = [
        for (var index = 1; index < RushLevel.all.length; index++)
          if (RushLevel.all[index - 1].starsFor(
                best[RushLevel.all[index - 1].id] ?? 0,
              ) >
              0)
            RushLevel.all[index].id,
      ];
      await settings.setStringList(_legacyUnlocksKey, legacyUnlocks);
    }
    return RushState(
      graphs: graphs,
      best: best,
      legacyUnlocks: legacyUnlocks.toSet(),
    );
  }

  /// Starts a new shift on [level].
  void start(RushLevel level) {
    final current = state.value;
    if (current == null || !current.isOpen(level)) return;
    state = AsyncData(
      current.copyWith(
        shift: RushShift.start(
          level,
          current.graphs[level.map]!,
          RushState.vehicle.spec,
        ),
        paused: false,
        improved: false,
      ),
    );
  }

  /// Runs the shift on by [seconds] of real time.
  Future<void> tick(double seconds) async {
    final current = state.value;
    final shift = current?.shift;
    if (current == null || shift == null || shift.isOver || current.paused) {
      return;
    }
    final next = shift.advance(seconds * RushState.minutesPerSecond);
    state = AsyncData(current.copyWith(shift: next));
    if (next.isOver) await _finish(next);
  }

  /// Applies a player's [command] to the running shift.
  void command(RushShift Function(RushShift shift) command) {
    final current = state.value;
    final shift = current?.shift;
    if (current == null || shift == null || current.paused) return;
    state = AsyncData(current.copyWith(shift: command(shift)));
  }

  /// Pauses or resumes the running shift.
  void togglePause() {
    final current = state.value;
    if (current?.shift == null || current!.shift!.isOver) return;
    state = AsyncData(current.copyWith(paused: !current.paused));
  }

  /// Leaves the shift and returns to the level list.
  void leave() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(clearShift: true, paused: false));
  }

  Future<void> _finish(RushShift shift) async {
    final current = state.value;
    if (current == null) return;
    final previous = current.best[shift.level.id];
    final improved = previous == null || shift.score > previous;
    GameDiagnostics.event('rush_finished', {
      'level': shift.level.id,
      'score': shift.score,
      'stars': shift.stars,
    });
    if (!improved) return;
    state = AsyncData(
      current.copyWith(
        best: {...current.best, shift.level.id: shift.score},
        improved: true,
      ),
    );
    final settings = await SharedPreferences.getInstance();
    await settings.setInt('$bestPrefix${shift.level.id}', shift.score);
  }
}
