/// One reminder to show at [at], mentioning [streak] when it is above zero.
typedef ReminderSlot = ({DateTime at, int streak});

/// Plans the next [days] daily challenge reminders at [hour] local time.
List<ReminderSlot> planReminders({
  required DateTime now,
  required bool playedToday,
  required int streak,
  int hour = 18,
  int days = 3,
}) {
  final today = DateTime(now.year, now.month, now.day, hour);
  final first = playedToday || !now.isBefore(today)
      ? DateTime(now.year, now.month, now.day + 1, hour)
      : today;
  final keepsStreak = playedToday || first == today;
  return [
    for (var day = 0; day < days; day++)
      (
        at: DateTime(first.year, first.month, first.day + day, hour),
        streak: day == 0 && keepsStreak ? streak : 0,
      ),
  ];
}
