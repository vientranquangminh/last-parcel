import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/common/resources/app_params.dart';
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

  testWidgets('the splash stays centered and then opens Trials in landscape', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(780, 360);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 20, right: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 20, right: 48);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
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
    final centre = tester.getCenter(find.byKey(const ValueKey('splash-brand')));
    expect(centre, const Offset(390, 180));
    final mark = tester.getCenter(find.byKey(const ValueKey('splash-mark')));
    final title = tester.getCenter(find.byKey(const ValueKey('splash-title')));
    expect(mark.dx, centre.dx);
    expect(title.dx, centre.dx);
    expect(mark.dy, lessThan(centre.dy));
    expect(title.dy, greaterThan(centre.dy));
    await tester.pump(
      AppParams.splashDuration - const Duration(milliseconds: 1),
    );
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

  testWidgets('the portrait fallback centers enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.getCenter(find.byKey(const ValueKey('splash-brand'))),
      const Offset(160, 320),
    );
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
