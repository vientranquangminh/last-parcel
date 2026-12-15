import 'dart:convert';

import 'package:flutter_template/features/delivery/data/model/career.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_trial.dart';
import 'package:flutter_template/features/delivery/presentation/view/delivery_trials_page.dart';
import 'package:flutter_template/features/delivery/presentation/widget/career_widgets.dart';
import 'package:flutter_template/features/delivery/presentation/widget/trials_result_dialog.dart';
import 'package:flutter_template/generated/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpPage(WidgetTester tester, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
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
}

Finder _button(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(ChunkyButton),
);

Future<Map<String, Object?>> _savedCareer() async {
  final prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString('career_v1')!) as Map<String, Object?>;
}

void main() {
  testWidgets('a fresh career opens with John\'s story', (tester) async {
    await _pumpPage(tester, {});
    expect(find.byKey(const ValueKey('prologue')), findsOneWidget);
    expect(find.byKey(const ValueKey('prologue-page-0')), findsOneWidget);
    var pages = 0;
    while (find.byKey(const ValueKey('prologue')).evaluate().isNotEmpty) {
      if (find.byKey(const ValueKey('prologue-cast')).evaluate().isNotEmpty) {
        expect(find.byKey(const ValueKey('cast-john')), findsOneWidget);
        expect(find.byKey(const ValueKey('cast-mai')), findsOneWidget);
        expect(find.byKey(const ValueKey('cast-tuan')), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('prologue-next')));
      await tester.pumpAndSettle();
      pages++;
    }
    expect(pages, greaterThan(5));
    expect(tester.takeException(), isNull);
    expect(await _savedCareer(), containsPair('seen', contains('intro')));
  });

  testWidgets('the prologue can be skipped and is not shown again', (
    tester,
  ) async {
    await _pumpPage(tester, {});
    await tester.tap(find.byKey(const ValueKey('prologue-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('prologue')), findsNothing);
    expect(await _savedCareer(), containsPair('seen', contains('intro')));
  });

  testWidgets('a life goal is bought from the header and tells its story', (
    tester,
  ) async {
    await _pumpPage(tester, {
      'trial_stars_1': 3,
      'career_v1': jsonEncode({
        'seed': 1,
        'savings': 400,
        'seen': ['intro'],
      }),
    });
    expect(find.byKey(const ValueKey('career-stage')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('career-goals')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('career-goals-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('career-buy-scooter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('story-card')), findsOneWidget);
    while (find.byKey(const ValueKey('story-card')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('story-continue')));
      await tester.pumpAndSettle();
    }
    final saved = await _savedCareer();
    expect(saved['savings'], 400 - LifeGoal.scooter.cost);
    expect(saved['goals'], contains('scooter'));
    expect(find.text('${400 - LifeGoal.scooter.cost} coins'), findsOneWidget);
  });

  testWidgets('a defense is bought ahead of a disaster', (tester) async {
    await _pumpPage(tester, {
      'trial_stars_1': 3,
      'career_v1': jsonEncode({
        'seed': 1,
        'savings': 500,
        'seen': ['intro'],
      }),
    });
    await tester.tap(find.byKey(const ValueKey('career-prepare')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('career-prepare-dialog')), findsOneWidget);
    await tester.tap(_button('career-defense-rain'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final saved = await _savedCareer();
    expect(saved['defenses'], containsPair('rain', 1));
    expect(saved['savings'], lessThan(500));
  });

  testWidgets('the aftermath counts the loss and refunds after a video', (
    tester,
  ) async {
    var watched = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CareerAftermathDialog(
            loss: const CareerLoss(
              kind: TrialHazardKind.flood,
              exposure: 600,
              defended: 200,
              insured: 0,
              performance: 0,
              vansLost: 1,
              borrowed: 50,
              recoveryLevels: 5,
            ),
            age: 30,
            rewardLabel: 'Watch',
            onReward: () async {
              watched++;
              return 200;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('-400'), findsOneWidget);
    expect(find.byKey(const ValueKey('career-borrowed')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('career-refund')));
    await tester.pumpAndSettle();
    expect(watched, 1);
    expect(find.byKey(const ValueKey('career-refunded')), findsOneWidget);
    expect(find.byKey(const ValueKey('career-refund')), findsNothing);
  });

  testWidgets('reduced motion shows the career header without waiting', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'trial_stars_1': 3,
      'career_v1': jsonEncode({
        'seed': 1,
        'savings': 120,
        'seen': ['intro'],
      }),
    });
    tester.view.physicalSize = const Size(1000, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true, size: Size(1000, 650)),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DeliveryTrialsPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('120 coins'), findsOneWidget);
  });

  testWidgets('the garage swaps the vehicle John drives', (tester) async {
    await _pumpPage(tester, {
      'trial_stars_1': 3,
      'career_v1': jsonEncode({
        'seed': 1,
        'goals': ['scooter'],
        'seen': ['intro'],
      }),
    });
    await tester.tap(find.byKey(const ValueKey('career-vehicle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('career-garage')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('career-vehicle-scooter')),
      findsOneWidget,
    );
    await tester.tap(_button('career-vehicle-rentedScooter'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('career-garage')), findsNothing);
    expect(await _savedCareer(), containsPair('vehicle', 'rentedScooter'));
  });

  for (final (seed, struck) in [(1, true), (5, false)]) {
    testWidgets(
      'a disaster level reveals ${struck ? 'a strike' : 'a false '
                'alarm'} only once it starts',
      (tester) async {
        await _pumpPage(tester, {
          for (var level = 1; level <= 13; level++) 'trial_stars_$level': 3,
          'career_v1': jsonEncode({
            'seed': seed,
            'seen': ['intro', 'hint-14'],
          }),
        });
        expect(find.byKey(const ValueKey('career-hint')), findsOneWidget);
        expect(find.byKey(const ValueKey('career-strike')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('trial-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('career-briefing-start')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey(struck ? 'career-strike' : 'career-spared')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('career-alarm-go')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('career-alarm-go')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('the goals timeline hides the stages John has not reached', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CareerGoalsDialog(
            career: Career(savings: 400),
            stars: 0,
            cleared: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('career-buy-scooter')), findsOneWidget);
    for (final stage in [
      CareerStage.shop,
      CareerStage.carrier,
      CareerStage.crisis,
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('career-stage-${stage.name}')),
          matching: find.text('???'),
        ),
        findsWidgets,
      );
    }
  });
}
