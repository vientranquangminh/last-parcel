import 'daily_offers.dart';
import 'road_graph.dart';

/// The puzzle everyone plays on one calendar date.
class DailyChallenge {
  DailyChallenge(this.date, RoadGraph base)
    : offers = generateDay(
        base,
        firstDay + date.difference(DateTime.utc(2026)).inDays % dayRange,
        seed: seedOf(date),
        capacity: 5,
        onTime: District.industrial.goal,
      );

  static const firstDay = 16;
  static const dayRange = 14;

  final DateTime date;
  final DailyOffers offers;

  /// Returns the date key, such as 2026-12-14, shared by every player.
  String get key => keyOf(date);

  /// Returns the UTC calendar date of [moment].
  static DateTime dateOf(DateTime moment) {
    final utc = moment.toUtc();
    return DateTime.utc(utc.year, utc.month, utc.day);
  }

  /// Returns the date key of [date].
  static String keyOf(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Returns the generator seed of [date].
  static int seedOf(DateTime date) =>
      date.year * 10000 + date.month * 100 + date.day;
}

/// Returns the streak after playing on [today], given the last played date.
int nextStreak({
  required String today,
  required String? lastPlayed,
  required String yesterday,
  required int streak,
}) {
  if (lastPlayed == today) return streak;
  if (lastPlayed == yesterday) return streak + 1;
  return 1;
}
