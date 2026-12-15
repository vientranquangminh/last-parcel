import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/delivery_day_notifier.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_template/features/delivery/presentation/view/delivery_trials_page.dart';
import 'package:flutter_template/features/splash/presentation/view/splash_page.dart';
import 'package:flutter_template/my_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final fixture = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Opens the app with an offline session on the fixture graph.
  Future<void> open(WidgetTester tester) async {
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
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
  }

  testWidgets('the splash plays and then opens Trials', (tester) async {
    await open(tester);
    await tester.pump();
    expect(find.byType(SplashPage), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.byType(DeliveryTrialsPage), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(SplashPage), findsNothing);
    expect(find.byType(DeliveryTrialsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping the splash skips it', (tester) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(SplashPage));
    await tester.pumpAndSettle();
    expect(find.byType(DeliveryTrialsPage), findsOneWidget);
  });
}
