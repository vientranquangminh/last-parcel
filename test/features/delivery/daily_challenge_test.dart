import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/daily_challenge.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/daily_challenge_notifier.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_template/my_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  testWidgets('the delivery header opens a playable daily challenge', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        challengeClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 14),
        ),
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
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
    await tester.runAsync(() => container.read(gameSessionProvider.future));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Play today's challenge"));
    await tester.runAsync(() => container.read(dailyChallengeProvider.future));
    await tester.pumpAndSettle();
    expect(find.text('Daily challenge · 2026-12-14'), findsOneWidget);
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
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Dispatch'), findsOneWidget);
  });
}
