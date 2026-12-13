import 'package:flutter/services.dart';
import 'package:flutter_template/features/delivery/data/repository/cosmetic_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'a queued restore for an old account never reaches the store SDK',
    () async {
      const channel = MethodChannel('purchases_flutter');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final methods = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        methods.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      var uid = 'old-account';
      final store = CosmeticStore('test_key', () => uid);
      final restore = store.restore(uid);
      uid = 'new-account';
      await expectLater(restore, throwsFormatException);
      expect(methods, isEmpty);
    },
  );
}
