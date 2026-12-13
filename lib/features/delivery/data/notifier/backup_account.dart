import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final backupAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final backupUserProvider = StreamProvider<User?>(
  (ref) => ref.watch(backupAuthProvider).userChanges(),
);
