import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../extensions/platform_ext.dart';
import '../resources/app_interaction_theme.dart';
import '../resources/app_params.dart';
import 'app_tap_target.dart';

/// Side navigation for wide windows, showing the same items as the bottom bar; tabs in [badges] show a dot.
class AppPlatformNavigationRail extends StatelessWidget {
  const AppPlatformNavigationRail({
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

  @override
  Widget build(BuildContext context) {
    return context.isCupertino ? _cupertino(context) : _material(context);
  }

  /// Returns [icon] with a dot when the tab at [index] is in [badges].
  Widget _dotted(BuildContext context, Widget icon, int index) => Badge(
    isLabelVisible: badges.contains(index),
    backgroundColor: Theme.of(context).colorScheme.secondary,
    child: icon,
  );

  /// Builds a Material [NavigationRail] coloured like the bottom bar.
  Widget _material(BuildContext context) {
    final barTheme = NavigationBarTheme.of(context);
    return ColoredBox(
      color: barTheme.backgroundColor ?? Colors.transparent,
      child: SafeArea(
        right: false,
        child: NavigationRail(
          selectedIndex: currentIndex,
          onDestinationSelected: onSelected,
          labelType: NavigationRailLabelType.all,
          minWidth: AppParams.navRailWidth.w,
          groupAlignment: 0,
          backgroundColor: barTheme.backgroundColor,
          indicatorColor: barTheme.indicatorColor,
          destinations: [
            for (var i = 0; i < items.length; i++)
              NavigationRailDestination(
                icon: _dotted(context, items[i].icon, i),
                selectedIcon: _dotted(context, items[i].activeIcon, i),
                label: Text(items[i].label ?? ''),
              ),
          ],
        ),
      ),
    );
  }

  /// Builds a column of tab items styled like a Cupertino tab bar.
  Widget _cupertino(BuildContext context) {
    final theme = CupertinoTheme.of(context);
    final labelStyle = theme.textTheme.tabLabelTextStyle;
    return ColoredBox(
      color: theme.barBackgroundColor,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: AppParams.navRailWidth.w,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < items.length; i++)
                _CupertinoRailItem(
                  item: items[i],
                  icon: _dotted(
                    context,
                    i == currentIndex ? items[i].activeIcon : items[i].icon,
                    i,
                  ),
                  selected: i == currentIndex,
                  activeColor: theme.primaryColor,
                  inactiveColor: labelStyle.color,
                  labelStyle: labelStyle,
                  onTap: () => onSelected(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One tappable icon and label of the Cupertino rail.
class _CupertinoRailItem extends StatelessWidget {
  const _CupertinoRailItem({
    required this.item,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.labelStyle,
    required this.onTap,
  });

  final BottomNavigationBarItem item;
  final Widget icon;
  final bool selected;
  final Color activeColor;
  final Color? inactiveColor;
  final TextStyle labelStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? activeColor : inactiveColor;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: AppTapTarget(
        onTap: onTap,
        builder: (context, focused, hovered) => Container(
          padding: EdgeInsets.symmetric(
            vertical: AppParams.navRailItemSpacing.h,
          ),
          decoration: BoxDecoration(
            color: hovered ? scheme.surfaceContainerHighest : null,
            borderRadius: BorderRadius.circular(AppParams.radius12.r),
            border: focused
                ? Border.fromBorderSide(AppInteractionTheme.focusRing(scheme))
                : null,
          ),
          child: IconTheme(
            data: IconThemeData(color: color, size: AppParams.navIconSize.r),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                ExcludeSemantics(
                  child: Text(
                    item.label ?? '',
                    style: labelStyle.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
