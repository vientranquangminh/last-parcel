import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../extensions/build_context_ext.dart';
import '../resources/app_language.dart';
import 'app_platform_modal_sheet.dart';
import 'app_platform_text_button.dart';

Future<void> showAppLanguagePicker(BuildContext context, WidgetRef ref) async {
  final current = Localizations.localeOf(context);
  final locale = await showAppModalSheet<Locale>(
    context,
    builder: (context) => SingleChildScrollView(
      padding: EdgeInsets.all(16.r),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.localization.language,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final (code, name) in const [
            ('en', 'English'),
            ('vi', 'Tiếng Việt'),
            ('ar', 'العربية'),
          ])
            Semantics(
              selected: current.languageCode == code,
              child: AppPlatformTextButton(
                text: name,
                icon: current.languageCode == code ? Icons.check : null,
                onPressed: () => Navigator.of(context).pop(Locale(code)),
              ),
            ),
        ],
      ),
    ),
  );
  if (context.mounted && locale != null && locale != current) {
    await ref.read(appLanguageProvider.notifier).select(locale);
  }
}
