import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repository/cosmetic_store.dart';
import 'backup_account.dart';

final cosmeticStoreProvider = Provider<CosmeticStore>(
  (ref) => CosmeticStore(
    CosmeticStore.key,
    () => ref.read(backupAuthProvider).currentUser?.uid,
  ),
);

final cosmeticCatalogProvider = FutureProvider<CosmeticCatalog>((ref) async {
  if (CosmeticStore.key.isEmpty) return const CosmeticCatalog({}, {});
  final store = ref.watch(cosmeticStoreProvider);
  final uid = await ref.watch(
    backupUserProvider.selectAsync((user) => user?.uid),
  );
  return store.catalog(uid);
});
