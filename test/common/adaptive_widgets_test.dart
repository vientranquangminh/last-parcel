import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_template/common/widgets/app_circular_progress_indicator.dart';
import 'package:flutter_template/common/widgets/app_platform_elevated_button.dart';
import 'package:flutter_template/common/widgets/app_platform_list_tile.dart';
import 'package:flutter_template/common/widgets/app_platform_nav_bar.dart';
import 'package:flutter_template/common/widgets/app_platform_navigation_rail.dart';
import 'package:flutter_template/common/widgets/app_platform_segmented_control.dart';
import 'package:flutter_template/common/widgets/app_platform_slider.dart';
import 'package:flutter_template/common/widgets/app_platform_switch.dart';
import 'package:flutter_template/common/widgets/app_platform_text_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/screen_util.dart';

const _items = [
  BottomNavigationBarItem(icon: Icon(Icons.home), label: 'A'),
  BottomNavigationBarItem(icon: Icon(Icons.star), label: 'B'),
];

/// Pumps a page of shared widgets with the theme set to [platform].
Future<void> _pumpWidgets(WidgetTester tester, TargetPlatform platform) {
  return tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: platform),
      builder: screenUtilBuilder,
      home: Scaffold(
        body: Row(
          children: [
            AppPlatformNavigationRail(
              items: _items,
              currentIndex: 0,
              onSelected: (_) {},
              badges: const {1},
            ),
            Expanded(
              child: Column(
                children: [
                  AppPlatformElevatedButton(onPressed: () {}, text: 'Go'),
                  AppPlatformSwitch(value: true, onChanged: (_) {}),
                  AppPlatformSlider(value: 0.5, onChanged: (_) {}),
                  AppPlatformSegmentedControl<int>(
                    segments: const {0: 'One', 1: 'Two'},
                    selected: 0,
                    onChanged: (_) {},
                  ),
                  AppPlatformTextField(controller: TextEditingController()),
                  AppPlatformListTile(title: const Text('Row'), onTap: () {}),
                  const SizedBox(
                    width: 40,
                    height: 40,
                    child: AppCircularProgressIndicator(),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: AppPlatformNavBar(
          currentIndex: 0,
          onSelected: (_) {},
          items: _items,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('uses Material widgets on Android', (tester) async {
    await _pumpWidgets(tester, TargetPlatform.android);

    expect(tester.takeException(), isNull);
    expect(find.byType(ElevatedButton), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(CupertinoButton), findsNothing);
  });

  testWidgets('uses Cupertino widgets on iOS', (tester) async {
    await _pumpWidgets(tester, TargetPlatform.iOS);

    expect(tester.takeException(), isNull);
    expect(find.byType(CupertinoButton), findsOneWidget);
    expect(find.byType(CupertinoSwitch), findsOneWidget);
    expect(find.byType(CupertinoSlider), findsOneWidget);
    expect(find.byType(CupertinoTextField), findsOneWidget);
    expect(find.byType(CupertinoListTile), findsOneWidget);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(find.byType(CupertinoTabBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
  });
}
