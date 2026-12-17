import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/presentation/view/delivery_trials_page.dart';
import 'package:flutter_template/features/delivery/presentation/widget/trial_map.dart';
import 'package:flutter_template/features/delivery/presentation/widget/trial_route_touch.dart';
import 'package:flutter_template/features/delivery/presentation/widget/trials_result_dialog.dart';
import 'package:flutter_template/flavor_config.dart';
import 'package:flutter_template/generated/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _told = {
  'career_v1': '{"seen":["intro"],"goals":["scooter"]}',
  'trial_walkthrough_done': true,
  'trial_music_enabled': false,
  'trial_effects_enabled': false,
};

void main() {
  testWidgets('a single held stroke plans a whole level for one dispatch', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      ..._told,
      'trial_stars_1': 3,
      'trial_stars_2': 3,
    });
    tester.view.physicalSize = const Size(740, 350);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DeliveryTrialsPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trial-continue')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Bridge closes at 9s · reopens at 31s'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('trial-show-examples')));
    await tester.pumpAndSettle();
    expect(find.text('9–31s'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trial-lesson-done')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('career-briefing-start')));
    await tester.pumpAndSettle();

    final map = find.byType(TrialMap);
    final board = find.byKey(const ValueKey('trial-map'));
    final clock = find.byKey(const ValueKey('trial-clock'));
    final dispatch = find.byKey(const ValueKey('trial-dispatch'));
    final view = find.byKey(const ValueKey('trial-map-mode'));
    final layer = find.byKey(const ValueKey('trial-draw-gesture'));
    final trace = tester.widget<TrialRouteTouch>(find.byType(TrialRouteTouch));
    final boardRect = tester.getRect(board);
    Offset point(String id) =>
        tester.getTopLeft(layer) + trace.project(trace.run.level.points[id]!);
    final depot = point('depot');
    final market = point('market');
    final midRoad = Offset.lerp(depot, market, .5)!;
    expect(tester.widget<TrialMap>(map).planning, isTrue);
    expect(tester.widget<Text>(clock).data, contains('Planning paused'));
    expect(find.text('Bridge closes at 9s · reopens at 31s'), findsOneWidget);
    await tester.tap(view);
    await tester.pump();
    expect(layer, findsNothing);
    await tester.tap(view);
    await tester.pump();
    expect(layer, findsOneWidget);

    await tester.tapAt(midRoad);
    await tester.tap(find.byKey(const ValueKey('trial-pin-market')));
    await tester.pump();
    expect(trace.run.trail, isEmpty);
    expect(trace.run.canDispatch, isFalse);
    final offRoad = await tester.startGesture(market);
    await offRoad.moveTo(depot);
    await offRoad.up();
    expect(trace.run.trail, isEmpty);

    expect(find.byKey(const ValueKey('trial-routing-mode')), findsNothing);

    final touch = await tester.startGesture(depot);
    final bend = midRoad + const Offset(0, 4);
    await touch.moveTo(bend);
    await tester.pump();
    expect(trace.run.trail, isNotEmpty);
    expect(
      tester.getCenter(find.byKey(const ValueKey('trial-draw-end'))),
      bend,
    );
    await touch.moveTo(bend + const Offset(0, 45));
    await tester.pump();
    expect(
      find.text('Stay on the road and continue from the dot'),
      findsOneWidget,
    );
    final clip = tester.getCenter(find.byKey(const ValueKey('trial-draw-end')));
    expect(clip.dy, greaterThan(bend.dy));
    expect(clip.dy, lessThan(bend.dy + 20));
    await touch.moveTo(clip);
    await touch.moveTo(market);
    await tester.pump();
    expect(
      trace.project(trace.run.drawingEnd) + tester.getTopLeft(layer),
      market,
    );
    expect(trace.run.canDispatch, isFalse);
    for (final stop in [
      'depot',
      'clinic',
      'depot',
      'westBank',
      'eastBank',
      'market',
      'bakery',
    ]) {
      await touch.moveTo(point(stop));
      await tester.pump();
      expect(
        trace.project(trace.run.drawingEnd) + tester.getTopLeft(layer),
        point(stop),
      );
    }
    await touch.up();
    await tester.pumpAndSettle();
    expect(trace.run.drawingOrders, hasLength(3));
    expect(trace.run.canDispatch, isTrue);

    await tester.tap(dispatch);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3, milliseconds: 100));
    expect(layer, findsNothing);
    expect(tester.widget<TrialMap>(map).planning, isFalse);
    expect(tester.getRect(board), boardRect);
    expect(tester.widget<Text>(clock).data, isNot(contains('Planning paused')));
    final tip = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('trial-tip-'),
    );
    expect(tip, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(tip);
    await tester.pump();
    expect(find.byKey(const ValueKey('trial-tips')), findsOneWidget);
    await tester.tap(view);
    await tester.pump();
    await tester.pump(const Duration(seconds: 17));
    expect(trace.run.onTime, 2);
    expect(trace.run.atDepot, isFalse);
    expect(tester.widget<TrialMap>(map).planning, isTrue);
    expect(tester.getRect(board), boardRect);
    await tester.pump(const Duration(seconds: 25));
    expect(trace.run.onTime, 3);
    expect(trace.run.finished, isTrue);
  });

  testWidgets(
    'manual planning shows reloads and reveals lateness only during the run',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        ..._told,
        'trial_stars_1': 3,
        'trial_stars_2': 3,
      });
      tester.view.physicalSize = const Size(1000, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DeliveryTrialsPage(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('trial-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('career-briefing-start')));
      await tester.pumpAndSettle();
      final layer = find.byKey(const ValueKey('trial-draw-gesture'));
      final renderer = tester.widget<TrialRouteTouch>(
        find.byType(TrialRouteTouch),
      );
      final run = renderer.run;
      Offset point(String id) =>
          tester.getTopLeft(layer) + renderer.project(run.level.points[id]!);
      expect(find.text('Trip 1 · 0/2 slots'), findsOneWidget);
      final finger = await tester.startGesture(point('depot'));
      await finger.moveTo(point('market'));
      await tester.pump();
      expect(find.text('Trip 1 · 1/2 slots'), findsOneWidget);
      await finger.moveTo(point('bakery'));
      await tester.pump();
      expect(find.text('Trip 1 · 2/2 slots'), findsOneWidget);
      expect(
        find.text('No remaining parcel fits. Draw to the depot to reload.'),
        findsOneWidget,
      );
      expect(find.text('Reload here'), findsOneWidget);
      expect(run.canDispatch, isFalse);
      await finger.moveTo(point('market'));
      await finger.moveTo(point('depot'));
      await tester.pump();
      expect(find.text('Trip 2 · 0/2 slots'), findsOneWidget);
      expect(find.text('Reload here'), findsNothing);
      await finger.moveTo(point('clinic'));
      await finger.up();
      await tester.pumpAndSettle();

      final clinic = run.level.parcels.singleWhere(
        (parcel) => parcel.id == 'clinic',
      );
      expect(run.plannedTrip.roadWaitSeconds, greaterThan(0));
      expect(run.plannedTrip.arrivals[clinic]?.onTime(clinic), isFalse);
      expect(find.text('Planned trips · 2'), findsOneWidget);
      expect(find.text('3 parcels'), findsOneWidget);
      expect(find.text('Trip 1'), findsOneWidget);
      expect(find.text('Trip 2'), findsOneWidget);
      expect(find.textContaining('ETA'), findsNothing);
      expect(find.textContaining('Expected road wait'), findsNothing);
      expect(find.textContaining('late'), findsNothing);
      expect(find.text('Bridge closes at 9s · reopens at 31s'), findsOneWidget);
      expect(find.textContaining('Receives'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('trial-dispatch')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('On board · 2/2 slots'), findsOneWidget);
      await tester.pump(const Duration(seconds: 13));
      expect(find.textContaining('Road closed · waiting'), findsOneWidget);
      expect(find.textContaining(RegExp(r'[0-9]+s late')), findsNothing);
      await tester.pump(const Duration(seconds: 35));
      await tester.pumpAndSettle();
      expect(run.arrivalOf(clinic)?.onTime(clinic), isFalse);
      expect(find.textContaining(RegExp(r'[0-9]+s late')), findsOneWidget);
    },
  );

  for (final balance in [0, 12]) {
    testWidgets(
      'the canal pass checks and spends the saved coins ($balance starting)',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          ..._told,
          'career_v1': jsonEncode({
            'seen': ['intro'],
            'goals': ['scooter'],
            'savings': balance,
          }),
          for (var level = 1; level <= 9; level++) 'trial_stars_$level': 3,
        });
        tester.view.physicalSize = const Size(1060, 550);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: DeliveryTrialsPage(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('trial-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('career-briefing-start')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Canal Pass'), findsOneWidget);
        final layer = find.byKey(const ValueKey('trial-draw-gesture'));
        final trace = tester.widget<TrialRouteTouch>(
          find.byType(TrialRouteTouch),
        );
        Offset point(String id) =>
            tester.getTopLeft(layer) +
            trace.project(trace.run.level.points[id]!);
        final touch = await tester.startGesture(point('depot'));
        for (final stop in [
          'westNorth',
          'pier',
          'westNorth',
          'depot',
          'bakery',
          'depot',
          'westNorth',
          'pier',
          'market',
          'clinic',
        ]) {
          await touch.moveTo(point(stop));
          await tester.pump();
        }
        await touch.up();
        await tester.pumpAndSettle();
        expect(trace.run.canDispatch, isTrue);
        expect(trace.run.drawnPassCost, 4);
        expect(find.text('Dispatch · pay 4 coins'), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        int saved() =>
            (jsonDecode(prefs.getString('career_v1')!) as Map)['savings']
                as int;
        expect(saved(), balance);
        final dispatch = find.byKey(const ValueKey('trial-dispatch'));
        if (balance == 0) {
          expect(
            find.text('Need 4 coins for this pass. Try the free road.'),
            findsOneWidget,
          );
          await tester.tap(dispatch);
          await tester.pump();
          expect(trace.run.started, isFalse);
          expect(saved(), 0);
        } else {
          await tester.tap(dispatch);
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          expect(trace.run.started, isTrue);
          expect(saved(), balance - 4);
          await tester.pump(const Duration(seconds: 16));
          expect(saved(), balance - 4);
        }
      },
    );
  }

  testWidgets('a drawn plan requires a depot visit for the oversized parcel', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({..._told, 'trial_stars_1': 3});
    tester.view.physicalSize = const Size(1000, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DeliveryTrialsPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trial-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('career-briefing-start')));
    await tester.pumpAndSettle();

    final draw = tester.widget<TrialRouteTouch>(find.byType(TrialRouteTouch));
    await _stroke(tester, ['corner', 'bakery', 'corner', 'market']);
    expect(draw.run.drawingNeedsReload, isTrue);
    expect(draw.run.canDispatch, isFalse);
    await _stroke(tester, ['corner', 'depot', 'corner', 'bakery', 'florist']);
    expect(draw.run.drawingLoads.map((load) => load.length), [2, 1]);
    expect(draw.run.canDispatch, isTrue);
    expect(find.textContaining('late'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('trial-dispatch')));
    await tester.pump();
    expect(draw.run.loadedSlots, 2);
    await tester.pump(const Duration(seconds: 18));
    expect(draw.run.loadedSlots, 0);
    expect(draw.run.headingForReload, isTrue);
    await tester.pump(const Duration(seconds: 24));
    expect(draw.run.stars, 3);
  });

  testWidgets('staging can choose and save an animated courier look', (
    tester,
  ) async {
    final previous = FlavorConfig.instance;
    FlavorConfig(appFlavor: Flavor.staging);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      FlavorConfig(
        appFlavor: previous.appFlavor,
        flavorValues: previous.flavorValues,
      );
    });
    SharedPreferences.setMockInitialValues(_told);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DeliveryTrialsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trial-settings')));
    await tester.pumpAndSettle();
    final wardrobe = find.byKey(const ValueKey('trial-courier-looks'));
    await tester.ensureVisible(wardrobe);
    await tester.tap(wardrobe);
    await tester.pumpAndSettle();
    expect(find.text('Pond Hopper'), findsOneWidget);
    expect(find.text('Toast Express'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('courier-look-frog')));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('trial_courier_look'), 'frog');
    final map = tester.widget<TrialMap>(find.byType(TrialMap));
    expect(map.look.name, 'frog');
    expect(map.run.capacity, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sound effects and music settings save independently', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(_told);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DeliveryTrialsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trial-settings')));
    await tester.pumpAndSettle();
    final effects = find.byKey(const ValueKey('trial-effects-switch'));
    await tester.ensureVisible(effects);
    await tester.tap(effects);
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('trial_effects_enabled'), isTrue);
    expect(prefs.getBool('trial_music_enabled'), isFalse);
  });

  testWidgets('the walkthrough pauses at the first tip and saves completion', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      ..._told,
      'trial_walkthrough_done': false,
    });
    tester.view.physicalSize = const Size(760, 350);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DeliveryTrialsPage(),
      ),
    );
    await tester.pumpAndSettle();
    final coach = find.byKey(const ValueKey('trial-walkthrough'));
    expect(coach, findsOneWidget);
    expect(find.byKey(const ValueKey('trial-draw-demo')), findsOneWidget);
    expect(find.text('A · Bakery'), findsNothing);
    await _stroke(tester, ['corner', 'bakery']);
    expect(
      tester.widget<TrialMap>(find.byType(TrialMap)).run.canDispatch,
      isTrue,
    );
    expect(find.text('Dispatch'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trial-dispatch')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    final tip = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('trial-tip-'),
    );
    expect(tip, findsOneWidget);
    expect(coach, findsOneWidget);
    expect(find.text('25s left'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('25s left'), findsOneWidget);
    await tester.tap(tip);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('trial-tips')), findsOneWidget);
    expect(find.text('25s left'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trial-guide-dismiss')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(coach, findsNothing);
    expect(find.text('23s left'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('trial_walkthrough_done'), isTrue);
  });

  testWidgets('the campaign fits a narrow screen with enlarged text', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({..._told});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DeliveryTrialsPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getCenter(find.byKey(const ValueKey('trial-settings'))).dy,
      tester.getCenter(find.byKey(const ValueKey('trial-map-mode'))).dy,
    );
    await tester.tap(find.byTooltip('Choose a level'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two misses require a rewarded video to unlock a hint', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({..._told, 'trial_stars_6': 3});
    tester.view.physicalSize = const Size(1000, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DeliveryTrialsPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trial-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('career-briefing-start')));
    await tester.pumpAndSettle();
    final hint = find.byKey(const ValueKey('trial-reveal-hint'));
    for (var attempt = 1; attempt <= 2; attempt++) {
      await _stroke(tester, ['pier', 'depot', 'market']);
      await tester.tap(find.byKey(const ValueKey('trial-dispatch')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(hint, attempt == 1 ? findsNothing : findsOneWidget);
      if (attempt == 1) {
        await tester.tap(find.byKey(const ValueKey('trial-retry')));
        await tester.pumpAndSettle();
      }
    }
    expect(find.text('No hint video available.'), findsOneWidget);
    expect(tester.widget<TextButton>(hint).onPressed, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('trial_hint_7'), isNull);
    expect(find.byKey(const ValueKey('trial-hint-route')), findsNothing);
  });

  testWidgets('a drawn shortcut can damage fragile cargo during playback', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      ..._told,
      for (var level = 1; level <= 3; level++) 'trial_stars_$level': 1,
    });
    tester.view.physicalSize = const Size(740, 350);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DeliveryTrialsPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trial-level-4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('career-briefing-start')));
    await tester.pumpAndSettle();
    final draw = tester.widget<TrialRouteTouch>(find.byType(TrialRouteTouch));
    await _stroke(tester, [
      'yard',
      'factory',
      'florist',
      'turn',
      'yard',
      'depot',
      'clinic',
    ]);
    await tester.tap(find.byKey(const ValueKey('trial-dispatch')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 18));
    final flowers = draw.run.level.parcels.first;
    expect(draw.run.arrivalOf(flowers)?.damaged, isTrue);
    expect(find.text('Damaged on the rough road'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'one drawn delivery unlocks the next level on a landscape screen',
    (tester) async {
      SharedPreferences.setMockInitialValues({..._told});
      tester.view.physicalSize = const Size(740, 350);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DeliveryTrialsPage(),
        ),
      );
      await tester.pumpAndSettle();

      final map = find.byKey(const ValueKey('trial-map'));
      final board = tester.getSize(map);
      expect(board.width, greaterThan(740 * .65));
      expect(board.height, greaterThan(350 * .60));
      expect(
        tester.getCenter(find.byKey(const ValueKey('trial-settings'))).dx,
        greaterThan(740 * .9),
      );
      expect(find.textContaining('First Delivery'), findsOneWidget);
      expect(
        find.text('Draw to the Bakery to plan your first delivery.'),
        findsOneWidget,
      );
      final pin = find.byKey(const ValueKey('trial-pin-bakery'));
      expect(
        find.descendant(of: pin, matching: find.text('Bakery')),
        findsOneWidget,
      );
      await _stroke(tester, ['corner', 'bakery']);
      await tester.tap(find.byKey(const ValueKey('trial-dispatch')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 7));
      await tester.pump();
      final popup = find.byKey(const ValueKey('trial-result-dialog'));
      expect(popup, findsOneWidget);
      Finder star(int number) =>
          find.byKey(ValueKey('trial-result-star-$number'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(star(1), findsOneWidget);
      expect(star(2), findsNothing);
      await tester.pump(const Duration(milliseconds: 330));
      expect(star(2), findsOneWidget);
      expect(star(3), findsNothing);
      await tester.pump(const Duration(milliseconds: 320));
      expect(star(3), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Level cleared'), findsOneWidget);
      expect(
        find.descendant(of: popup, matching: find.text('7s')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: popup, matching: find.text('1/1')),
        findsOneWidget,
      );
      expect(find.text('Delivered · 1'), findsOneWidget);
      expect(find.text('To deliver'), findsNothing);
      final delivered = find.byKey(const ValueKey('trial-parcel-bakery'));
      expect(
        find.descendant(
          of: delivered,
          matching: find.byIcon(Icons.thumb_up_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: popup,
          matching: find.byKey(const ValueKey('trial-result-medal')),
        ),
        findsOneWidget,
      );
      expect(find.text('Speed medal earned'), findsOneWidget);
      expect(find.text('New best'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('trial_stars_1'), 3);
      expect(prefs.getInt('trial_best_1'), 7);
      await tester.tap(find.byKey(const ValueKey('trial-result-next')));
      await tester.pumpAndSettle();
      expect(popup, findsNothing);
      expect(find.textContaining('Two Parcels'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reduced motion shows exactly the earned stars without waiting', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const TrialsResultDialog(
          level: 9,
          stars: 2,
          seconds: 31,
          onTime: 2,
          parcels: 3,
          hasNext: true,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('trial-result-star-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('trial-result-star-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('trial-result-star-3')), findsNothing);
    expect(find.text('31s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the briefing sells insurance, then the drive can speed up and '
      'drop tips', (tester) async {
    SharedPreferences.setMockInitialValues({
      ..._told,
      for (var level = 1; level <= 3; level++) 'trial_stars_$level': 3,
    });
    tester.view.physicalSize = const Size(1000, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DeliveryTrialsPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('career-road')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trial-level-4')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('career-briefing')), findsOneWidget);
    final insure = find.byKey(const ValueKey('career-briefing-insure'));
    await tester.ensureVisible(insure);
    await tester.pumpAndSettle();
    await tester.tap(insure);
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('career_v1'), contains('"insured":true'));
    await tester.tap(find.byKey(const ValueKey('career-briefing-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('trial-map')), findsOneWidget);

    await _stroke(tester, [
      'clinic',
      'depot',
      'yard',
      'factory',
      'yard',
      'depot',
      'yard',
      'turn',
      'florist',
    ]);
    await tester.tap(find.byKey(const ValueKey('trial-dispatch')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final speed = find.byKey(const ValueKey('trial-speed'));
    expect(speed, findsOneWidget);
    await tester.tap(speed);
    await tester.pump();
    expect(find.text('×2'), findsOneWidget);
    final tip = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('trial-tip-'),
    );
    for (var i = 0; i < 60 && tip.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tip, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(tip);
    await tester.pump();
    expect(find.byKey(const ValueKey('trial-tips')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _stroke(WidgetTester tester, List<String> nodes) async {
  final layer = find.byKey(const ValueKey('trial-draw-gesture'));
  final draw = tester.widget<TrialRouteTouch>(find.byType(TrialRouteTouch));
  final origin = tester.getTopLeft(layer);
  final gesture = await tester.startGesture(
    origin + draw.project(draw.run.drawingEnd),
  );
  for (final node in nodes) {
    await gesture.moveTo(origin + draw.project(draw.run.level.points[node]!));
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
}
