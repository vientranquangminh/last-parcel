import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/presentation/widget/delivery_map.dart';
import 'package:flutter_template/generated/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/screen_util.dart';

void main() {
  testWidgets('customers react to how their parcel arrived', (tester) async {
    for (final (mood, label) in [
      (CustomerMood.happy, 'Happy customer'),
      (CustomerMood.satisfied, 'Satisfied customer'),
      (CustomerMood.angry, 'Angry customer'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: screenUtilBuilder,
          home: Scaffold(
            body: CustomerReaction(key: ValueKey(mood), mood: mood),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
  });

  test('landmarks mark every named address and skip junctions', () {
    expect(deliveryLandmark('flower'), DeliveryLandmark.florist);
    expect(deliveryLandmark('park'), DeliveryLandmark.park);
    expect(deliveryLandmark('lane'), isNull);
    expect(deliveryLandmark('depot'), isNull);
  });
}
