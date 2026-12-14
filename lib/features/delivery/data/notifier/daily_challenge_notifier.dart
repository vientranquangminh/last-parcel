import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../common/utils/game_diagnostics.dart';
import '../model/daily_challenge.dart';
import '../model/daily_leaderboard.dart';
import '../model/delivery_plan.dart';
import '../model/garage.dart';
import '../model/prototype_day.dart';
import '../model/road_graph.dart';
import '../model/route_coach.dart';
import '../repository/daily_leaderboard_repository.dart';
import 'backup_account.dart';
import 'daily_reminder.dart';
import 'delivery_day_notifier.dart';

final challengeClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// The daily challenge's planning state and the player's records.
class DailyChallengeState extends Equatable {
  DailyChallengeState({
    required this.challenge,
    required this.graph,
    required this.benchmark,
    List<DeliveryOrder> selected = const [],
    this.result,
    this.best,
    this.streak = 0,
  }) : selected = List.unmodifiable(selected);

  final DailyChallenge challenge;
  final RoadGraph graph;
  final RouteBenchmark? benchmark;
  final List<DeliveryOrder> selected;
  final DeliveryPlan? result;
  final int? best;
  final int streak;

  static const vehicle = FleetVehicle.scooter;

  /// Returns the plan for the selected orders.
  DeliveryPlan get preview => planDelivery(
    graph: graph,
    vehicle: vehicle.spec,
    orders: selected,
    shiftMinutes: prototypeShiftMinutes,
    pair: challenge.offers.pair,
  );

  /// Returns a copy with the given fields replaced.
  DailyChallengeState copyWith({
    List<DeliveryOrder>? selected,
    DeliveryPlan? result,
    bool clearResult = false,
    int? best,
    int? streak,
  }) => DailyChallengeState(
    challenge: challenge,
    graph: graph,
    benchmark: benchmark,
    selected: selected ?? this.selected,
    result: clearResult ? null : result ?? this.result,
    best: best ?? this.best,
    streak: streak ?? this.streak,
  );

  @override
  List<Object?> get props => [challenge.key, selected, result, best, streak];
}

final dailyLeaderboardProvider = FutureProvider.autoDispose
    .family<DailyLeaderboard?, String>((ref, day) async {
      final repository = ref.watch(dailyLeaderboardRepositoryProvider);
      if (repository == null) return null;
      ref.watch(backupUserProvider);
      final board = await repository.load(day);
      final local = ref.read(dailyChallengeProvider).value;
      final best = local?.challenge.key == day ? local?.best : null;
      if (board.me == null ||
          best == null ||
          best <= 0 ||
          (board.score ?? 0) >= best) {
        return board;
      }
      await repository.submit(day, best);
      return repository.load(day);
    });

final dailyChallengeProvider =
    AsyncNotifierProvider<DailyChallengeNotifier, DailyChallengeState>(
      DailyChallengeNotifier.new,
    );

/// Runs the daily challenge and keeps its best score and play streak.
class DailyChallengeNotifier extends AsyncNotifier<DailyChallengeState> {
  static const _bestPrefix = 'daily_best_';
  static const streakKey = 'daily_streak';
  static const lastKey = 'daily_last';

  @override
  Future<DailyChallengeState> build() async {
    final base = await ref.watch(residentialRoadGraphProvider.future);
    final today = DailyChallenge.dateOf(ref.read(challengeClockProvider)());
    final challenge = DailyChallenge(today, base);
    final settings = await SharedPreferences.getInstance();
    final yesterday = DailyChallenge.keyOf(
      today.subtract(const Duration(days: 1)),
    );
    final last = settings.getString(lastKey);
    final streak = last == challenge.key || last == yesterday
        ? settings.getInt(streakKey) ?? 0
        : 0;
    final graph = challenge.offers.graph;
    return DailyChallengeState(
      challenge: challenge,
      graph: graph,
      best: settings.getInt('$_bestPrefix${challenge.key}'),
      streak: streak,
      benchmark: benchmarkRoutes(
        graph: graph,
        vehicle: DailyChallengeState.vehicle.spec,
        offers: challenge.offers.orders,
        shiftMinutes: prototypeShiftMinutes,
        pair: challenge.offers.pair,
      ),
    );
  }

  /// Adds or removes [order] from the route while planning.
  void toggle(DeliveryOrder order) {
    final current = state.value;
    if (current == null || current.result != null) return;
    final selected = [...current.selected];
    if (!selected.remove(order)) selected.add(order);
    state = AsyncData(current.copyWith(selected: selected));
  }

  /// Moves [order] one stop earlier while planning.
  void moveEarlier(DeliveryOrder order) {
    final current = state.value;
    if (current == null || current.result != null) return;
    final index = current.selected.indexOf(order);
    if (index <= 0) return;
    final selected = [...current.selected]
      ..removeAt(index)
      ..insert(index - 1, order);
    state = AsyncData(current.copyWith(selected: selected));
  }

  /// Loads the best route into the plan so testers can see the answer.
  void showAnswer() {
    final current = state.value;
    final best = current?.benchmark?.mostProfit;
    if (current == null || current.result != null || best == null) return;
    state = AsyncData(
      current.copyWith(selected: [for (final stop in best.stops) stop.order]),
    );
  }

  /// Runs the planned route and records the score and streak.
  Future<void> dispatch() async {
    final current = state.value;
    if (current == null || current.result != null) return;
    final plan = current.preview;
    if (!plan.canDispatch) return;
    final settings = await SharedPreferences.getInstance();
    final key = current.challenge.key;
    final yesterday = DailyChallenge.keyOf(
      current.challenge.date.subtract(const Duration(days: 1)),
    );
    final streak = nextStreak(
      today: key,
      lastPlayed: settings.getString(lastKey),
      yesterday: yesterday,
      streak: current.streak,
    );
    final best = current.best == null || plan.profit > current.best!
        ? plan.profit
        : current.best!;
    final improved = current.best == null || best > current.best!;
    await settings.setInt('$_bestPrefix$key', best);
    await settings.setInt(streakKey, streak);
    await settings.setString(lastKey, key);
    state = AsyncData(
      current.copyWith(result: plan, best: best, streak: streak),
    );
    if (improved && best > 0) unawaited(_submit(key, best));
    unawaited(ref.read(dailyReminderProvider.notifier).refresh());
    GameDiagnostics.event('daily_challenge_played', {
      'date': key,
      'profit': plan.profit,
      'streak': streak,
    });
  }

  /// Sends a new best [score] to the leaderboard and refreshes it.
  Future<void> _submit(String day, int score) async {
    final repository = ref.read(dailyLeaderboardRepositoryProvider);
    if (repository == null) return;
    try {
      await repository.submit(day, score);
    } on Object catch (error) {
      GameDiagnostics.event('leaderboard_submit_failed', {
        'error': error.runtimeType.toString(),
      });
    }
    ref.invalidate(dailyLeaderboardProvider(day));
  }

  /// Clears the result so the player can plan again.
  void retry() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(selected: const [], clearResult: true));
  }
}
