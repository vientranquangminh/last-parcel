import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../generated/l10n.dart';

final appLanguageProvider = AsyncNotifierProvider<AppLanguage, Locale>(
  AppLanguage.new,
);

class AppLanguage extends AsyncNotifier<Locale> {
  static const defaultLocale = Locale('en');
  static const names = {'en': 'English', 'vi': 'Tiếng Việt', 'ar': 'العربية'};
  static const _storageKey = 'app_language';

  @override
  Future<Locale> build() async {
    final settings = await SharedPreferences.getInstance();
    final code = settings.getString(_storageKey);
    return AppLocalizations.supportedLocales.firstWhere(
      (locale) => locale.languageCode == code,
      orElse: () => defaultLocale,
    );
  }

  Future<void> select(Locale locale) async {
    if (!AppLocalizations.supportedLocales.contains(locale)) return;
    await future;
    final settings = await SharedPreferences.getInstance();
    await settings.setString(_storageKey, locale.languageCode);
    state = AsyncData(locale);
  }
}
