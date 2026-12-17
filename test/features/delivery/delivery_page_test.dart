import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/city_project.dart';
import 'package:flutter_template/features/delivery/data/model/dispatch_rule.dart';
import 'package:flutter_template/features/delivery/data/model/garage.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_template/features/delivery/presentation/widget/trials_result_dialog.dart';
import 'package:flutter_template/my_app.dart';
import 'package:flutter_template/navigation/app_routes.dart';
import 'package:flutter_template/navigation/route_const.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'career_v1': '{"seen":["intro"]}',
    }),
  );

  testWidgets(
    'offline entry plans, reorders, settles and replays a delivery day',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          gameSessionProvider.overrideWith(
            (ref) async => (
              graph: await ref.watch(residentialRoadGraphProvider.future),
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
      await tester.tap(find.byTooltip('Choose a level'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('trial-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('trial-open-warehouse')));
      await tester.pumpAndSettle();
      expect(find.text('Last Parcel'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('warehouse-back-to-trials')),
        findsOneWidget,
      );
      expect(find.text('Pick orders to plan your route.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('market')),
          matching: find.text('Load 1 · 30 coins'),
        ),
        findsOneWidget,
      );

      Future<void> tapKey(String key) async {
        final control = find.byKey(ValueKey(key));
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await tapKey('toggle-market');
      await tapKey('toggle-bakery');
      expect(find.textContaining('Late ·'), findsOneWidget);
      await tapKey('toggle-flower');
      expect(
        find.text('Over capacity. Remove an order or change vehicle.'),
        findsOneWidget,
      );
      await tapKey('toggle-flower');
      await tapKey('move-bakery');
      expect(find.textContaining('Late ·'), findsNothing);

      await tester.tap(find.text('Dispatch'));
      await tester.pump();
      expect(
        container.read(deliveryDayProvider).phase,
        DeliveryPhase.delivering,
      );
      await tester.tap(find.text('Pause'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 20));
      expect(
        container.read(deliveryDayProvider).phase,
        DeliveryPhase.delivering,
      );
      await tester.tap(find.text('1× speed'));
      await tester.pump();
      expect(find.text('3× speed'), findsOneWidget);
      await tester.tap(find.text('Skip animation'));
      await tester.pumpAndSettle();
      expect(find.text('2 on time · 0 late'), findsOneWidget);
      expect(find.text('Shift cleared'), findsOneWidget);
      int bonus() => container
          .read(deliveryDayProvider)
          .achievements
          .fold(0, (total, item) => total + item.reward);
      final firstBonus = bonus();
      expect(firstBonus, greaterThan(0));
      expect(find.textContaining('First clear'), findsOneWidget);
      expect(find.textContaining('+$firstBonus coins'), findsOneWidget);
      final total = 141 + firstBonus;
      expect(find.text('Scooter fund · $total/250 coins'), findsOneWidget);
      expect(find.text('$total coins'), findsOneWidget);
      container.read(deliveryDayProvider.notifier).settle();
      expect(container.read(deliveryDayProvider).coins, total);
      await tester.tap(find.text('Replay this day'));
      await tester.pumpAndSettle();
      expect(find.text('${50 + firstBonus} coins'), findsOneWidget);

      await tapKey('toggle-market');
      await tapKey('toggle-bakery');
      await tapKey('move-bakery');
      await tester.tap(find.text('Dispatch'));
      await tester.pumpAndSettle();
      expect(find.text('$total coins'), findsOneWidget);
      await tester.tap(find.text('Next day'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Day 2'), findsOneWidget);
      expect(find.text('$total coins'), findsOneWidget);
      expect(container.read(deliveryDayProvider).offers, hasLength(4));
      expect(container.read(deliveryDayProvider).selected, isEmpty);

      final daily = container.read(deliveryDayProvider).daily!;
      final pair = daily.pair!;
      expect(find.text('Pair bonus · +${pair.reward} coins'), findsOneWidget);
      await tapKey('toggle-${pair.firstId}');
      await tapKey('toggle-${pair.secondId}');
      final dayNotifier = container.read(deliveryDayProvider.notifier);
      if (dayNotifier.preview(daily.graph).pairReward == 0) {
        await tapKey('move-${pair.secondId}');
      }
      expect(
        find.text('Pair bonus included · +${pair.reward} coins'),
        findsOneWidget,
      );
      final payout = dayNotifier.preview(daily.graph).profit;
      await tester.tap(find.text('Dispatch'));
      await tester.pumpAndSettle();
      expect(
        find.text('Pair bonus earned · +${pair.reward} coins'),
        findsOneWidget,
      );
      expect(container.read(deliveryDayProvider).coins, 141 + payout + bonus());
      await tester.tap(find.byKey(const ValueKey('warehouse-back-to-trials')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('trial-dispatch')), findsOneWidget);
    },
  );
  final fixture = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  testWidgets('the result compares the route with the best one', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        gameSessionProvider.overrideWith(
          (ref) async => (
            graph: fixture,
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
    final market = find.byKey(const ValueKey('toggle-market'));
    await tester.ensureVisible(market);
    await tester.pumpAndSettle();
    await tester.tap(market);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dispatch'));
    await tester.pump();
    await tester.tap(find.text('Skip animation'));
    await tester.pumpAndSettle();
    expect(find.text('+36 coins'), findsOneWidget);
    expect(
      find.text('Your vehicle could earn 55 more on another route.'),
      findsOneWidget,
    );
    final reveal = find.text('Compare routes');
    await tester.ensureVisible(reveal);
    await tester.pumpAndSettle();
    await tester.tap(reveal);
    await tester.pumpAndSettle();
    expect(
      find.text('Best: Riverside Bakery → Corner Market · 91 coins'),
      findsOneWidget,
    );
    final retry = find.text('Retry with a route for 3/3 stars');
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(container.read(deliveryDayProvider).selected.map((o) => o.id), [
      'bakery',
      'market',
    ]);
  });
  testWidgets('a garage rule sends the second vehicle beside the route', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        gameSessionProvider.overrideWith(
          (ref) async => (
            graph: fixture,
            store: null,
            cloud: null,
            initial: DeliveryDayState(
              garage: const Garage.initial().select(FleetVehicle.scooter),
            ),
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
    await tester.tap(find.byTooltip('Garage'));
    await tester.pumpAndSettle();
    final create = find.text('Create rule');
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(
      container.read(deliveryDayProvider).rule,
      const DispatchRule(vehicle: FleetVehicle.bicycle),
    );
    final remove = find.text('Remove rule');
    await tester.ensureVisible(remove);
    await tester.pumpAndSettle();
    expect(find.text('Cargo limit · 2'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    final bakery = find.byKey(const ValueKey('toggle-bakery'));
    await tester.ensureVisible(bakery);
    await tester.pumpAndSettle();
    await tester.tap(bakery);
    await tester.pumpAndSettle();
    expect(find.text('Auto Bicycle: 1 stop · +74 coins'), findsOneWidget);
    await tester.tap(find.text('Dispatch'));
    await tester.pumpAndSettle();
    expect(find.text('Auto Bicycle: 1 on time · +74 coins'), findsOneWidget);
    final day = container.read(deliveryDayProvider);
    final bonus = day.achievements.fold(0, (total, a) => total + a.reward);
    expect(day.coins, 50 + bonus + day.dispatchedPlan!.profit + 74);
  });
  testWidgets('the garage builds the greenway and previews its saving', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        gameSessionProvider.overrideWith(
          (ref) async => (
            graph: fixture,
            store: null,
            cloud: null,
            initial: DeliveryDayState(coins: 200, openingCoins: 200),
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
    await tester.tap(find.byTooltip('Garage'));
    await tester.pumpAndSettle();
    final build = find.text('Build · 180 coins');
    await tester.ensureVisible(build);
    await tester.pumpAndSettle();
    expect(find.text('City works'), findsOneWidget);
    expect(find.text('Park greenway'), findsOneWidget);
    expect(find.text('Riverside Bakery: 35 → 30 min'), findsOneWidget);
    await tester.tap(build);
    await tester.pumpAndSettle();
    expect(find.text('Built'), findsOneWidget);
    expect(container.read(deliveryDayProvider).coins, 50);
    expect(container.read(deliveryDayProvider).projects, {
      CityProject.greenway,
    });
  });
  testWidgets('defaults to English and remembers Vietnamese across launches', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('vi');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);

    Future<void> launch() async {
      final container = ProviderContainer(
        overrides: [
          gameSessionProvider.overrideWith(
            (_) async => (
              graph: fixture,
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
      await tester.pumpAndSettle();
    }

    await launch();
    await tester.tap(find.byTooltip('Depot menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếng Việt'));
    await tester.pumpAndSettle();
    expect(find.text('Ngôn ngữ'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await launch();
    await tester.tap(find.byTooltip('Menu trạm giao'));
    await tester.pumpAndSettle();
    expect(find.text('Ngôn ngữ'), findsOneWidget);
  });

  for (final size in [const Size(320, 640), const Size(412, 915)]) {
    testWidgets('tutorial help and dispatch fit at $size with enlarged text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = ProviderContainer(
        overrides: [
          gameSessionProvider.overrideWith(
            (_) async => (
              graph: fixture,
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
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Depot menu'));
      await tester.pumpAndSettle();
      final skip = find.text('Skip tips');
      await tester.ensureVisible(skip);
      await tester.pumpAndSettle();
      await tester.tap(skip);
      await tester.pumpAndSettle();
      expect(container.read(deliveryDayProvider).tutorialSkipped, isTrue);
      final help = find.text('How to play');
      await tester.ensureVisible(help);
      await tester.pumpAndSettle();
      await tester.tap(help);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Move the express stop earlier'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'the career header aligns its wallet and opens the landscape shop',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'career_v1': '{"seen":["intro"],"savings":748}',
        'trial_stars_5': 3,
      });
      tester.view.physicalSize = const Size(854, 404);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(goRouterProvider).go(AppRoutePath.trials);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const MyApp()),
      );
      await tester.pumpAndSettle();

      final axis = tester
          .getCenter(find.byKey(const ValueKey('career-profile')))
          .dy;
      for (final key in [
        'career-wallet',
        'career-vehicle',
        'career-goals',
        'trial-settings',
        'career-shop',
      ]) {
        expect(
          tester.getCenter(find.byKey(ValueKey(key))).dy,
          closeTo(axis, 1),
        );
      }
      expect(find.text('748 coins'), findsOneWidget);
      final board = tester.getRect(find.byKey(const ValueKey('trial-road-0')));
      final marker = tester.getRect(
        find.byKey(const ValueKey('career-current-marker')),
      );
      expect(marker.top, greaterThanOrEqualTo(board.top));
      expect(marker.bottom, lessThanOrEqualTo(board.bottom));
      await tester.tap(find.byKey(const ValueKey('career-shop')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shop-product-frog')), findsOneWidget);
      final frame = tester.getRect(
        find.byKey(const ValueKey('shop-shelf-looks')),
      );
      for (final look in ['carrot', 'frog', 'toaster']) {
        final button = find.byKey(ValueKey('shop-buy-$look'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        final action = tester.getRect(button);
        expect(
          frame.contains(action.bottomRight - const Offset(1, 1)),
          isTrue,
          reason: '$look: $action is inside $frame',
        );
      }
      await tester.tap(find.byKey(const ValueKey('shop-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('career-shop')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shop previews work without pricing or a Firebase session', (
    tester,
  ) async {
    final orientations = <List<Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          orientations.add(call.arguments as List<Object?>);
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
    tester.view.display
      ..size = const Size(800, 500)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.display.reset);
    final container = ProviderContainer(
      overrides: [
        gameSessionProvider.overrideWith(
          (_) async => (
            graph: fixture,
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
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Depot menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();
    expect(orientations.last, [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
    for (final product in ['carrot', 'frog', 'toaster']) {
      final action = tester.widget<ChunkyButton>(
        find.byKey(ValueKey('shop-buy-$product')),
      );
      expect(action.label, 'Unavailable');
      expect(action.onPressed, isNull);
    }
    await tester.tap(find.byKey(const ValueKey('shop-section-extras')));
    await tester.pumpAndSettle();
    expect(find.text('Sky blue scooter skin'), findsOneWidget);
    expect(find.text('Supporter depot'), findsOneWidget);
    expect(find.text('Remove banner ads'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('shop-restore')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('shop-back')));
    await tester.pumpAndSettle();
    expect(find.text('Last Parcel'), findsOneWidget);
    expect(orientations.last, ['DeviceOrientation.portraitUp']);
  });
}
