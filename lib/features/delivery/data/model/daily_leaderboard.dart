import 'package:equatable/equatable.dart';

/// One courier's best score on a daily leaderboard.
class LeaderboardEntry extends Equatable {
  const LeaderboardEntry({
    required this.id,
    required this.score,
    this.name = '',
  });

  final String id;
  final int score;
  final String name;

  /// Returns the short public code shown when the courier has no name.
  String get code => courierCode(id);

  @override
  List<Object?> get props => [id, score, name];
}

/// The top scores of one daily challenge and where the player stands.
class DailyLeaderboard extends Equatable {
  const DailyLeaderboard({
    required this.top,
    required this.players,
    this.me,
    this.name = '',
    this.score,
    this.rank,
  });

  static const size = 5;
  static const maxName = 20;

  final List<LeaderboardEntry> top;
  final String? me;
  final String name;
  final int players;
  final int? score;
  final int? rank;

  /// Whether the player's entry already shows in [top].
  bool get meInTop => top.any((entry) => entry.id == me);

  @override
  List<Object?> get props => [top, me, name, players, score, rank];
}

/// Returns the four-character public code of the courier [id].
String courierCode(String id) {
  final tail = id.length <= 4 ? id : id.substring(id.length - 4);
  return tail.toUpperCase();
}

/// Returns [name] trimmed to the length the leaderboard accepts.
String leaderboardName(String name) {
  final trimmed = name.trim();
  return trimmed.length <= DailyLeaderboard.maxName
      ? trimmed
      : trimmed.substring(0, DailyLeaderboard.maxName).trim();
}
