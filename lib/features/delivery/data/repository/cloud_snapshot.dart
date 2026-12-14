import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'local_checkpoint.dart';

class CloudSnapshot {
  const CloudSnapshot(
    this.revision,
    this.commitId,
    this.payload,
    this.updatedAt,
  );
  factory CloudSnapshot.fromData(Map<String, dynamic> data) {
    final schema = data['schemaVersion'];
    final content = data['contentVersion'];
    if ((schema is int && schema > LocalCheckpoint.latestSchema) ||
        (content is int && content > 1)) {
      throw UnsupportedCheckpoint();
    }
    if (!_supportsSchema(schema) || data['contentVersion'] != 1) {
      throw const FormatException('Unsupported cloud snapshot version.');
    }
    return CloudSnapshot(
      data['revision'] as int,
      data['commitId'] as String,
      data['payload'] as String,
      (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  final int revision;
  final String commitId;
  final String payload;
  final DateTime? updatedAt;
}

bool _supportsSchema(Object? schema) =>
    schema is int && schema >= 1 && schema <= LocalCheckpoint.latestSchema;

class CloudConflict implements Exception {
  const CloudConflict(this.remote);
  final CloudSnapshot? remote;
}

abstract interface class CloudSnapshots {
  Future<CloudSnapshot?> read();
  Future<int> write(int baseRevision, String commitId, String payload);
}

class FirestoreSnapshots implements CloudSnapshots {
  FirestoreSnapshots(FirebaseFirestore firestore, String uid)
    : _reference = firestore.collection('saves').doc(uid);

  final DocumentReference<Map<String, dynamic>> _reference;

  @override
  Future<CloudSnapshot?> read() async {
    final doc = await _reference.get(const GetOptions(source: Source.server));
    final data = doc.data();
    return data == null ? null : CloudSnapshot.fromData(data);
  }

  @override
  Future<int> write(int baseRevision, String commitId, String payload) async {
    final json = jsonDecode(payload) as Map<String, dynamic>;
    final schema = json['schemaVersion'];
    if (utf8.encode(payload).length > 64 * 1024 ||
        !_supportsSchema(schema) ||
        json['contentVersion'] != 1) {
      throw const FormatException('Invalid cloud snapshot.');
    }
    return _reference.firestore.runTransaction((transaction) async {
      final data = (await transaction.get(_reference)).data();
      final remote = data == null ? null : CloudSnapshot.fromData(data);
      if (remote?.commitId == commitId && remote?.payload == payload) {
        return remote!.revision;
      }
      final revision = remote?.revision ?? 0;
      if (revision != baseRevision) throw CloudConflict(remote);
      transaction.set(_reference, {
        'schemaVersion': schema,
        'contentVersion': 1,
        'revision': revision + 1,
        'commitId': commitId,
        'updatedAt': FieldValue.serverTimestamp(),
        'payload': payload,
        'summary': {'day': json['day'], 'coins': json['coins']},
      });
      return revision + 1;
    });
  }
}
