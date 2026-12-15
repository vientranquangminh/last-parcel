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
    expect(find.byKey(const ValueKey('story-card')), findsOneWidget);
    while (find.byKey(const ValueKey('story-card')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('story-continue')));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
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
}
