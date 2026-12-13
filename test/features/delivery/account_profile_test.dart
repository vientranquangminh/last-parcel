import 'dart:io';

import 'package:flutter_template/features/delivery/data/repository/account_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'a failed identity delete leaves backup suspended and can be retried',
    () async {
      final root = Directory.systemTemp.createTempSync();
      addTearDown(() => root.deleteSync(recursive: true));
      final profile = AccountProfile(root, 'signed-in');
      final otherProfile = AccountProfile(root, 'other');
      otherProfile.directory.createSync(recursive: true);
      final guest = File('${root.path}/guest.json')
        ..writeAsStringSync('guest save');
      final steps = <String>[];

      Future<void> delete({required bool fail}) => profile.delete(
        reauthenticate: () async => steps.add('reauthenticate'),
        suspendBackup: () {
          expect(profile.deletionPending, isTrue);
          steps.add('suspend');
        },
        deleteCloud: () async => steps.add('cloud'),
        deleteIdentity: () async {
          steps.add('auth');
          if (fail) throw const SocketException('offline');
        },
      );

      await expectLater(delete(fail: true), throwsA(isA<SocketException>()));
      expect(steps, ['reauthenticate', 'suspend', 'cloud', 'auth']);
      expect(AccountProfile(root, 'signed-in').deletionPending, isTrue);
      await delete(fail: false);
      expect(profile.directory.existsSync(), isFalse);
      expect(otherProfile.directory.existsSync(), isTrue);
      expect(guest.readAsStringSync(), 'guest save');
    },
  );
}
