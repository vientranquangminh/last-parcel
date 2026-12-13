import 'package:material_ui/material_ui.dart';

import '../extensions/build_context_ext.dart';
import 'app_platform_icon_button.dart';
import 'app_platform_text_field.dart';

/// Password field with a button that shows or hides the text.
class AppPasswordField extends StatefulWidget {
  const AppPasswordField({
    super.key,
    required this.controller,
    this.hintText,
    this.errorText,
    this.newPassword = false,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
  });

  final TextEditingController controller;
  final String? hintText;
  final String? errorText;
  final bool newPassword;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<AppPasswordField> createState() => _AppPasswordFieldState();
}

class _AppPasswordFieldState extends State<AppPasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.localization;
    return AppPlatformTextField(
      controller: widget.controller,
      hintText: widget.hintText,
      errorText: widget.errorText,
      obscureText: !_visible,
      keyboardType: TextInputType.visiblePassword,
      autofillHints: [
        widget.newPassword ? AutofillHints.newPassword : AutofillHints.password,
      ],
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
      suffix: AppPlatformIconButton(
        onPressed: () => setState(() => _visible = !_visible),
        icon: _visible
            ? Icons.visibility_off_outlined
            : Icons.visibility_outlined,
        tooltip: _visible ? l10n.hidePassword : l10n.showPassword,
        size: 20,
        compact: true,
      ),
    );
  }
}
