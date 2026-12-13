import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_template/common/widgets/orientation_policy.dart';
import 'package:flutter_test/flutter_test.dart';

const phone = Size(390, 844);
const tabletLandscape = Size(1180, 820);

void main() {
  group('OrientationPolicy', () {
    /// Pumps the policy on a display of [size] and returns the orientations it asked for.
    Future<List<Object?>> requested(WidgetTester tester, Size size) async {
      final calls = <List<Object?>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            calls.add(call.arguments as List<Object?>);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      tester.view.display
        ..size = size * 2
        ..devicePixelRatio = 2;
      addTearDown(tester.view.display.reset);
      await tester.pumpWidget(const OrientationPolicy(child: SizedBox()));
      return calls.last;
    }

    testWidgets('locks phones to portrait', (tester) async {
      expect(await requested(tester, phone), ['DeviceOrientation.portraitUp']);
    });

    testWidgets('lets tablets turn', (tester) async {
      expect(await requested(tester, tabletLandscape), isEmpty);
    });

    testWidgets('lets unfolded foldables turn', (tester) async {
      expect(await requested(tester, const Size(884, 1104)), isEmpty);
    });
  });
}
