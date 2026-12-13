import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_template/my_app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
      expect(find.text('Last Parcel'), findsOneWidget);
      expect(find.text('Pick orders to plan your route.'), findsOneWidget);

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
      expect(find.text('135 coins'), findsOneWidget);
      container.read(deliveryDayProvider.notifier).settle();
      expect(container.read(deliveryDayProvider).coins, 135);
      await tester.tap(find.text('Replay this day'));
      await tester.pumpAndSettle();
      expect(find.text('50 coins'), findsOneWidget);

      await tapKey('toggle-market');
      await tapKey('toggle-bakery');
      await tapKey('move-bakery');
      await tester.tap(find.text('Dispatch'));
      await tester.pumpAndSettle();
      expect(find.text('135 coins'), findsOneWidget);
      await tester.tap(find.text('Next day'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Day 2'), findsOneWidget);
      expect(find.text('135 coins'), findsOneWidget);
      expect(container.read(deliveryDayProvider).offers, hasLength(4));
      expect(container.read(deliveryDayProvider).selected, isEmpty);
    },
  );
}
