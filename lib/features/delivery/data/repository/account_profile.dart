import 'dart:convert';
import 'dart:io';

class AccountProfile {
  AccountProfile(Directory root, String uid)
    : directory = Directory(
        '${root.path}/profiles/${base64UrlEncode(utf8.encode(uid))}',
      );

  final Directory directory;
  File get _deletionMarker => File('${directory.path}/deletion-pending');
  bool get deletionPending => _deletionMarker.existsSync();

  Future<void> delete({
    required Future<void> Function() reauthenticate,
    required Future<void> Function() deleteCloud,
    required Future<void> Function() deleteIdentity,
    required void Function() suspendBackup,
  }) async {
    await reauthenticate();
    directory.createSync(recursive: true);
    _deletionMarker.writeAsStringSync('pending', flush: true);
    suspendBackup();
    await deleteCloud();
    await deleteIdentity();
    directory.deleteSync(recursive: true);
  }
}
