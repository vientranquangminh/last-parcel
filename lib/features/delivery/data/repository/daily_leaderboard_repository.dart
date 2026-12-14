import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/daily_leaderboard.dart';
import '../notifier/backup_account.dart';
import '../notifier/delivery_day_notifier.dart';

final dailyLeaderboardRepositoryProvider =
    Provider<DailyLeaderboardRepository?>(
      (ref) => Firebase.apps.isEmpty
          ? null
          : FirestoreDailyLeaderboard(
              ref.watch(backupFirestoreProvider),
              ref.watch(backupAuthProvider),
            ),
    );

/// Stores and reads the shared daily challenge scores.
abstract class DailyLeaderboardRepository {
  /// Records [score] as the signed-in player's best for the challenge [day].
  Future<void> submit(String day, int score);

  /// Returns the top scores of [day] and the signed-in player's rank.
  Future<DailyLeaderboard> load(String day);

  /// Sets the player's public [name] and shows it on their [day] entry.
  Future<void> rename(String day, String name);
}

/// Daily scores in Firestore, one entry per verified account.
class FirestoreDailyLeaderboard implements DailyLeaderboardRepository {
  FirestoreDailyLeaderboard(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// Returns the signed-in account when its email is verified.
  User? get _user {
    final user = _auth.currentUser;
    return user != null && user.emailVerified ? user : null;
  }

  CollectionReference<Map<String, dynamic>> _scores(String day) =>
      _db.collection('daily').doc(day).collection('scores');

  @override
  Future<void> submit(String day, int score) async {
    final user = _user;
    if (user == null) return;
    await _scores(day).doc(user.uid).set({
      'score': score,
      'name': leaderboardName(user.displayName ?? ''),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> rename(String day, String name) async {
    final user = _user;
    if (user == null) return;
    final clean = leaderboardName(name);
    await user.updateDisplayName(clean);
    final entry = await _scores(day).doc(user.uid).get();
    final score = entry.data()?['score'] as int?;
    if (score == null) return;
    await _scores(day).doc(user.uid).set({
      'score': score,
      'name': clean,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<DailyLeaderboard> load(String day) async {
    final user = _user;
    final scores = _scores(day);
    const server = GetOptions(source: Source.server);
    final top = await scores
        .orderBy('score', descending: true)
        .limit(DailyLeaderboard.size)
        .get(server);
    final players = (await scores.count().get()).count ?? 0;
    final mine = user == null ? null : await scores.doc(user.uid).get(server);
    final score = mine?.data()?['score'] as int?;
    final ahead = score == null
        ? null
        : (await scores.where('score', isGreaterThan: score).count().get())
              .count;
    return DailyLeaderboard(
      top: [
        for (final doc in top.docs)
          LeaderboardEntry(
            id: doc.id,
            score: doc.data()['score'] as int,
            name: doc.data()['name'] as String? ?? '',
          ),
      ],
      players: players,
      me: user?.uid,
      name: leaderboardName(user?.displayName ?? ''),
      score: score,
      rank: ahead == null ? null : ahead + 1,
    );
  }
}
