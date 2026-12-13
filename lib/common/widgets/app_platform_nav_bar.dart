import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../extensions/platform_ext.dart';

/// Bottom tab bar styled for the current platform; tabs in [badges] show a dot.
class AppPlatformNavBar extends StatelessWidget {
  const AppPlatformNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    this.badges = const {},
  });

  final List<BottomNavigationBarItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final Set<int> badges;

  /// Builds the tab bar, with a dot on each tab in [badges].
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget dotted(Widget icon, int index) => Badge(
      isLabelVisible: badges.contains(index),
      backgroundColor: scheme.secondary,
      child: icon,
    );
    final items = [
      for (var i = 0; i < this.items.length; i++)
        BottomNavigationBarItem(
          icon: dotted(this.items[i].icon, i),
          activeIcon: dotted(this.items[i].activeIcon, i),
          label: this.items[i].label,
          tooltip: this.items[i].tooltip,
        ),
    ];
    if (context.isCupertino) {
      return CupertinoTabBar(
        items: items,
        currentIndex: currentIndex,
        onTap: onSelected,
      );
    }
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onSelected,
      destinations: [
        for (final item in items)
          NavigationDestination(
            icon: item.icon,
            selectedIcon: item.activeIcon,
            label: item.label ?? '',
            tooltip: item.tooltip,
          ),
      ],
    );
  }
}
