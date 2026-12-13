import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../extensions/platform_ext.dart';
import '../resources/app_params.dart';
import 'app_platform_icon_button.dart';

/// Search field with a search icon and a clear button.
class AppPlatformSearchBar extends StatelessWidget {
  const AppPlatformSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.onSubmitted,
    this.hintText,
    this.clearTooltip,
    this.autofocus = false,
    this.focusNode,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? hintText;
  final String? clearTooltip;
  final bool autofocus;
  final FocusNode? focusNode;

  /// Empties the field and reports the empty text.
  void _clear() {
    controller.clear();
    onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textStyle = theme.textTheme.bodyLarge?.copyWith(
      color: scheme.onSurface,
    );
    final hintStyle = theme.textTheme.bodyLarge?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final radius = BorderRadius.circular(AppParams.radius12.r);

    if (context.isCupertino) {
      return CupertinoSearchTextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onSuffixTap: _clear,
        autofocus: autofocus,
        keyboardType: TextInputType.text,
        borderRadius: radius,
        backgroundColor: scheme.surfaceContainerHigh,
        itemColor: scheme.onSurfaceVariant,
        itemSize: 20.r,
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 10.h),
        placeholder: hintText,
        placeholderStyle: hintStyle,
        style: textStyle,
        cursorColor: scheme.primary,
      );
    }
    return SearchBar(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      hintText: hintText,
      textStyle: WidgetStatePropertyAll(textStyle),
      hintStyle: WidgetStatePropertyAll(hintStyle),
      autoFocus: autofocus,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.search,
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerLowest),
      side: WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: radius),
      ),
      constraints: BoxConstraints(minHeight: AppParams.buttonHeight.h),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12.w)),
      leading: Icon(Icons.search, size: 24.r, color: scheme.onSurfaceVariant),
      trailing: [
        ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : AppPlatformIconButton(
                  onPressed: _clear,
                  icon: Icons.close,
                  tooltip: clearTooltip,
                  color: scheme.onSurfaceVariant,
                  compact: true,
                ),
        ),
      ],
    );
  }
}
