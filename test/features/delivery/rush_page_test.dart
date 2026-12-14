import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/rush_shift.dart';
import 'package:flutter_template/features/delivery/data/notifier/rush_notifier.dart';
import 'package:flutter_template/features/delivery/presentation/view/rush_page.dart';
import 'package:flutter_template/generated/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/screen_util.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a rush shift takes orders live and records the best score', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: screenUtilBuilder,
          home: const RushPage(),
        ),
      ),
    );
    await tester.runAsync(() => container.read(rushProvider.future));
    await tester.pumpAndSettle();
    final first = RushLevel.all.first;
    final second = RushLevel.all[1];
    expect(find.text('Shift 1'), findsOneWidget);
    expect(find.byKey(ValueKey('rush-start-${second.id}')), findsNothing);
    expect(
      find.text('Win a star on the shift before to unlock'),
      findsNWidgets(2),
    );

    await tester.tap(find.byKey(ValueKey('rush-start-${first.id}')));
    await tester.pump();
    expect(find.text('Waiting for orders…'), findsOneWidget);
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final shift = container.read(rushProvider).value!.shift!;
    expect(shift.now, greaterThan(1));
    expect(shift.offers, isNotEmpty);
    final offer = shift.offers.first;

    await tester.tap(find.byKey(ValueKey('rush-accept-${offer.order.id}')));
    await tester.pump();
    expect(container.read(rushProvider).value!.shift!.waiting, [offer]);
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(ValueKey('rush-next-${offer.order.id}')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rush-go')));
    await tester.pump();
    expect(container.read(rushProvider).value!.shift!.going, isTrue);

    await tester.tap(find.byKey(const ValueKey('rush-pause')));
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    final paused = container.read(rushProvider).value!.shift!.now;
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(rushProvider).value!.shift!.now, paused);
    await tester.tap(find.byKey(const ValueKey('rush-pause')));
    await tester.pump();

    final notifier = container.read(rushProvider.notifier);
    while (container.read(rushProvider).value!.shift!.delivered.isEmpty) {
      await tester.runAsync(() => notifier.tick(1));
      await tester.pump();
    }
    expect(find.bySemanticsLabel('Happy customer'), findsOneWidget);

    await tester.runAsync(() => notifier.tick(first.shiftMinutes * 2));
    await tester.pumpAndSettle();
    final over = container.read(rushProvider).value!;
    expect(over.shift!.isOver, isTrue);
    expect(find.text('Shift over'), findsOneWidget);
    expect(over.best[first.id], over.shift!.score);
    expect(find.text('New best!'), findsOneWidget);
    final settings = await SharedPreferences.getInstance();
    expect(
      settings.getInt('${RushNotifier.bestPrefix}${first.id}'),
      over.shift!.score,
    );

    await tester.tap(find.byKey(const ValueKey('rush-levels')));
    await tester.pumpAndSettle();
    expect(find.text('Shift 1'), findsOneWidget);
  });
}
