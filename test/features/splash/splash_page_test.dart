import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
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
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'career_v1': '{"seen":["intro"]}',
    }),
  );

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
    tester.view.physicalSize = const Size(780, 360);
    tester.view.devicePixelRatio = 1;
    tester.view.display
      ..size = const Size(780, 360)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.display.reset);
    final orientations = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          orientations.add(call.arguments);
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await open(tester);
    await tester.pump();
    expect(find.byType(SplashPage), findsOneWidget);
    expect(
      tester.getCenter(find.byKey(const ValueKey('splash-scene'))).dx,
      greaterThan(
        tester.getCenter(find.byKey(const ValueKey('splash-title'))).dx,
      ),
    );
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.byType(DeliveryTrialsPage), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(SplashPage), findsNothing);
    expect(find.byType(DeliveryTrialsPage), findsOneWidget);
    expect(orientations, [
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('language is saved from the Trials home settings', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'trial_stars_9': 3,
      'career_v1': '{"seen":["intro"]}',
    });
    await open(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trial-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếng Việt'));
    await tester.pumpAndSettle();
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getString('app_language'),
      'vi',
    );
  });

  testWidgets('tapping the splash skips it', (tester) async {
    await open(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(SplashPage));
    await tester.pumpAndSettle();
    expect(find.byType(DeliveryTrialsPage), findsOneWidget);
  });
}
