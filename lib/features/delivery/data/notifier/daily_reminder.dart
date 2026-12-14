import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../common/resources/app_language.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../../../../generated/l10n.dart';
import '../model/daily_challenge.dart';
import '../model/daily_reminder_plan.dart';
import '../repository/daily_reminder_scheduler.dart';
import 'daily_challenge_notifier.dart';

final dailyReminderSchedulerProvider = Provider<DailyReminderScheduler>(
  (ref) => LocalDailyReminderScheduler(),
);

final dailyReminderProvider = AsyncNotifierProvider<DailyReminder, bool>(
  DailyReminder.new,
);

/// Whether the daily challenge reminder is on, and its schedule.
class DailyReminder extends AsyncNotifier<bool> {
  static const _key = 'daily_reminder';
  static const hour = 18;

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  /// Turns the reminder on once the system allows it, or off; returns the new state.
  Future<bool> setEnabled(bool enabled) async {
    final scheduler = ref.read(dailyReminderSchedulerProvider);
    try {
      if (enabled && !await scheduler.requestPermission()) return false;
      if (!enabled) await scheduler.cancel();
    } on Object {
      return false;
    }
    await (await SharedPreferences.getInstance()).setBool(_key, enabled);
    state = AsyncData(enabled);
    GameDiagnostics.event('daily_reminder', {'enabled': enabled.toString()});
    if (enabled) await refresh();
    return enabled;
  }

  /// Reschedules the next reminders from today's play and streak.
  Future<void> refresh() async {
    if (!await future) return;
    final settings = await SharedPreferences.getInstance();
    final now = ref.read(challengeClockProvider)();
    final today = DailyChallenge.dateOf(now);
    final last = settings.getString(DailyChallengeNotifier.lastKey);
    final yesterday = DailyChallenge.keyOf(
      today.subtract(const Duration(days: 1)),
    );
    final playedToday = last == DailyChallenge.keyOf(today);
    final streak = playedToday || last == yesterday
        ? settings.getInt(DailyChallengeNotifier.streakKey) ?? 0
        : 0;
    final locale =
        ref.read(appLanguageProvider).value ?? AppLanguage.defaultLocale;
    final strings = lookupAppLocalizations(locale);
    final slots = planReminders(
      now: now.toLocal(),
      playedToday: playedToday,
      streak: streak,
      hour: hour,
    );
    try {
      await ref.read(dailyReminderSchedulerProvider).schedule([
        for (final slot in slots)
          (
            at: slot.at,
            title: strings.reminderTitle,
            body: slot.streak > 0
                ? strings.reminderStreak(slot.streak)
                : strings.reminderBody,
          ),
      ], strings.reminderChannel);
    } on Object catch (error) {
      GameDiagnostics.event('daily_reminder_failed', {
        'error': error.runtimeType.toString(),
      });
    }
  }
}
