import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/common/utils/app_share.dart';
import 'package:flutter_template/features/delivery/data/model/daily_challenge.dart';
import 'package:flutter_template/features/delivery/data/model/daily_leaderboard.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/backup_account.dart';
import 'package:flutter_template/features/delivery/data/notifier/daily_challenge_notifier.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/repository/daily_leaderboard_repository.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_template/my_app.dart';
import 'package:flutter_template/navigation/app_routes.dart';
import 'package:flutter_template/navigation/route_const.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory leaderboard for one signed-in player.
class FakeLeaderboard implements DailyLeaderboardRepository {
  FakeLeaderboard({this.me});

  String? me;
  final scores = <String, Map<String, int>>{};
  final names = <String, String>{};
  final submitted = <(String, int)>[];

  @override
  Future<void> submit(String day, int score) async {
    final id = me;
    if (id == null) return;
    submitted.add((day, score));
    scores.putIfAbsent(day, () => {})[id] = score;
  }

  @override
  Future<void> rename(String day, String name) async {
    if (me case final id?) names[id] = leaderboardName(name);
  }

  @override
  Future<DailyLeaderboard> load(String day) async {
    final entries = scores[day] ?? const {};
    final sorted = entries.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final mine = entries[me];
    return DailyLeaderboard(
      top: [
        for (final entry in sorted.take(DailyLeaderboard.size))
          LeaderboardEntry(
            id: entry.key,
            score: entry.value,
            name: names[entry.key] ?? '',
          ),
      ],
      players: entries.length,
      me: me,
      name: names[me] ?? '',
      score: mine,
      rank: mine == null
          ? null
          : entries.values.where((value) => value > mine).length + 1,
    );
  }
}

void main() {
  final base = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every player gets the same puzzle for a date', () {
    final date = DateTime.utc(2026, 12, 14);
    final first = DailyChallenge(date, base);
    final again = DailyChallenge(
      DailyChallenge.dateOf(DateTime.utc(2026, 12, 14, 23, 59)),
      base,
    );
    expect(first.key, '2026-12-14');
    expect(again.key, first.key);
    expect(again.offers.orders, first.offers.orders);
    final other = DailyChallenge(DateTime.utc(2026, 12, 15), base);
    expect(other.offers.orders, isNot(first.offers.orders));
    for (var offset = 0; offset < 30; offset++) {
      final day = DailyChallenge(date.add(Duration(days: offset)), base);
      expect(day.offers.orders.length, greaterThanOrEqualTo(4));
    }
  });

  test('streaks grow on consecutive days and restart after a gap', () {
    expect(
      nextStreak(
        today: '2026-12-15',
        lastPlayed: '2026-12-14',
        yesterday: '2026-12-14',
        streak: 3,
      ),
      4,
    );
    expect(
      nextStreak(
        today: '2026-12-15',
        lastPlayed: '2026-12-15',
        yesterday: '2026-12-14',
        streak: 4,
      ),
      4,
    );
    expect(
      nextStreak(
        today: '2026-12-15',
        lastPlayed: '2026-12-10',
        yesterday: '2026-12-14',
        streak: 9,
      ),
      1,
    );
  });

  test('playing records the best score and the streak', () async {
    var now = DateTime.utc(2026, 12, 14, 9);
    ProviderContainer open() {
      final container = ProviderContainer(
        overrides: [challengeClockProvider.overrideWithValue(() => now)],
      );
      addTearDown(container.dispose);
      return container;
    }

    var container = open();
    var day = await container.read(dailyChallengeProvider.future);
    final notifier = container.read(dailyChallengeProvider.notifier);
    final best = day.benchmark!.mostProfit;
    final weaker = best.stops.first.order;
    notifier.toggle(weaker);
    await notifier.dispatch();
    day = container.read(dailyChallengeProvider).value!;
    final firstScore = day.result!.profit;
    expect(day.best, firstScore);
    expect(day.streak, 1);

    notifier.retry();
    for (final stop in best.stops) {
      notifier.toggle(stop.order);
    }
    await notifier.dispatch();
    day = container.read(dailyChallengeProvider).value!;
    expect(day.best, best.profit);
    expect(day.streak, 1);

    notifier
      ..retry()
      ..toggle(weaker);
    await notifier.dispatch();
    expect(container.read(dailyChallengeProvider).value!.best, best.profit);

    now = DateTime.utc(2026, 12, 15, 9);
    container = open();
    day = await container.read(dailyChallengeProvider.future);
    expect(day.best, isNull);
    expect(day.streak, 1);
    container
        .read(dailyChallengeProvider.notifier)
        .toggle(day.challenge.offers.orders.first);
    await container.read(dailyChallengeProvider.notifier).dispatch();
    expect(container.read(dailyChallengeProvider).value!.streak, 2);

    now = DateTime.utc(2026, 12, 18, 9);
    container = open();
    expect((await container.read(dailyChallengeProvider.future)).streak, 0);
  });

  test('the answer loads the best route into the plan', () async {
    final container = ProviderContainer(
      overrides: [
        challengeClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 14),
        ),
      ],
    );
    addTearDown(container.dispose);
    final day = await container.read(dailyChallengeProvider.future);
    container.read(dailyChallengeProvider.notifier).showAnswer();
    final answered = container.read(dailyChallengeProvider).value!;
    expect(answered.preview.profit, day.benchmark!.mostProfit.profit);
    expect(answered.selected, [
      for (final stop in day.benchmark!.mostProfit.stops) stop.order,
    ]);
  });

  test('the campaign answer loads the best-star route', () async {
    final container = ProviderContainer(
      overrides: [
        gameSessionProvider.overrideWith(
          (ref) async => (
            graph: base,
            store: null,
            cloud: null,
            initial: DeliveryDayState(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(gameSessionProvider.future);
    final notifier = container.read(deliveryDayProvider.notifier);
    final best = notifier.benchmark(base)!.mostStars;
    notifier.showAnswer(base);
    expect(container.read(deliveryDayProvider).selected, [
      for (final stop in best.stops) stop.order,
    ]);
    expect(notifier.preview(base).profit, best.profit);
  });

  test('a signed-in board catches up with the local best', () async {
    SharedPreferences.setMockInitialValues({'daily_best_2026-12-14': 90});
    final board = FakeLeaderboard(me: 'player-one')
      ..scores['2026-12-14'] = {'rival-abcd': 120, 'player-one': 40};
    final container = ProviderContainer(
      overrides: [
        challengeClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 14),
        ),
        dailyLeaderboardRepositoryProvider.overrideWithValue(board),
        backupUserProvider.overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);
    await container.read(dailyChallengeProvider.future);
    final loaded = await container.read(
      dailyLeaderboardProvider('2026-12-14').future,
    );
    expect(board.submitted, [('2026-12-14', 90)]);
    expect(loaded!.score, 90);
    expect(loaded.rank, 2);
    expect(loaded.players, 2);
    expect(courierCode('rival-abcd'), 'ABCD');
    expect(leaderboardName('  ${'x' * 30} '), 'x' * DailyLeaderboard.maxName);
  });

  testWidgets('the delivery header opens a playable daily challenge', (
    tester,
  ) async {
    final shared = <String>[];
    final board = FakeLeaderboard(me: 'player-one')
      ..scores['2026-12-14'] = {'rival-abcd': 9999}
      ..names['rival-abcd'] = 'Speedy';
    final container = ProviderContainer(
      overrides: [
        challengeClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 14),
        ),
        dailyLeaderboardRepositoryProvider.overrideWithValue(board),
        backupUserProvider.overrideWith((ref) => Stream.value(null)),
        appShareProvider.overrideWithValue((text) async => shared.add(text)),
        gameSessionProvider.overrideWith(
          (ref) async => (
            graph: base,
            store: null,
            cloud: null,
            initial: DeliveryDayState(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(goRouterProvider).go(AppRoutePath.delivery);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
    await tester.runAsync(() => container.read(gameSessionProvider.future));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Game modes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Play today's challenge"));
    await tester.runAsync(() => container.read(dailyChallengeProvider.future));
    await tester.pumpAndSettle();
    expect(find.text('Daily challenge · 2026-12-14'), findsOneWidget);
    double mapScale() => tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    await tester.tap(find.byKey(const ValueKey('map-zoomIn')));
    await tester.pump();
    expect(mapScale(), closeTo(1.4, .001));
    expect(find.byKey(const ValueKey('map-rotate')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('map-reset')));
    await tester.pump();
    expect(mapScale(), 1);
    final day = container.read(dailyChallengeProvider).value!;
    final order = day.benchmark!.mostProfit.stops.first.order;
    final toggle = find.byKey(ValueKey('toggle-${order.id}'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final dispatch = find.text('Dispatch');
    await tester.ensureVisible(dispatch);
    await tester.tap(dispatch);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.textContaining('of the best'), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(board.submitted, hasLength(1));
    expect(find.text('Speedy'), findsOneWidget);
    expect(find.textContaining('(you)'), findsOneWidget);
    expect(find.textContaining('Playing as Courier'), findsOneWidget);
    expect(find.text('Remind me tomorrow'), findsOneWidget);
    final share = find.text('Share');
    await tester.ensureVisible(share);
    await tester.tap(share);
    await tester.pump();
    expect(shared.single, startsWith('Last Parcel · Daily 2026-12-14'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Dispatch'), findsOneWidget);
  });
}
