import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../extensions/build_context_ext.dart';
import '../extensions/platform_ext.dart';

/// Text field styled for the current platform.
class AppPlatformTextField extends StatelessWidget {
  const AppPlatformTextField({
    super.key,
    required this.controller,
    this.hintText,
    this.minLines = 1,
    this.maxLines = 1,
    this.maxLength,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.keyboardType,
    this.obscureText = false,
    this.autofillHints,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.textAlign = TextAlign.start,
    this.autofocus = false,
    this.enabled = true,
    this.errorText,
    this.suffix,
  });

  final TextEditingController controller;
  final String? hintText;
  final int minLines;
  final int maxLines;
  final int? maxLength;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final TextAlign textAlign;
  final bool autofocus;
  final bool enabled;
  final String? errorText;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    if (!context.isCupertino) {
      return TextField(
        controller: controller,
        minLines: minLines,
        maxLines: maxLines,
        maxLength: maxLength,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        onChanged: onChanged,
        keyboardType: keyboardType,
        obscureText: obscureText,
        autofillHints: autofillHints,
        inputFormatters: inputFormatters,
        textCapitalization: textCapitalization,
        textAlign: textAlign,
        autofocus: autofocus,
        enabled: enabled,
        decoration: InputDecoration(
          hintText: hintText,
          border: const OutlineInputBorder(),
          counterText: '',
          errorText: errorText,
          suffixIcon: suffix,
        ),
      );
    }
    final field = CupertinoTextField(
      controller: controller,
      placeholder: hintText,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      keyboardType: keyboardType,
      obscureText: obscureText,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      textAlign: textAlign,
      autofocus: autofocus,
      enabled: enabled,
      suffix: suffix,
    );
    if (errorText == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        field,
        Padding(
          padding: EdgeInsets.only(top: 4.h),
          child: Text(
            errorText!,
            style: context.textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ),
      ],
    );
  }
}
