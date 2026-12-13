import 'dart:convert';
import 'dart:io';

import 'package:flutter_template/features/delivery/data/model/road_graph.dart';
import 'package:flutter_template/features/delivery/data/notifier/cloud_backup.dart';
import 'package:flutter_template/features/delivery/data/repository/cloud_snapshot.dart';
import 'package:flutter_template/features/delivery/data/repository/local_checkpoint.dart';
import 'package:flutter_template/features/delivery/data/state/delivery_day_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _Remote implements CloudSnapshots {
  CloudSnapshot? document;
  bool rejectRead = false;
  bool loseAcknowledgement = false;
  final attempts = <String>[];

  @override
  Future<CloudSnapshot?> read() async {
    if (rejectRead) throw const SocketException('offline');
    return document;
  }

  @override
  Future<int> write(int baseRevision, String commitId, String payload) async {
    attempts.add(commitId);
    final current = document;
    if (current?.commitId == commitId && current?.payload == payload) {
      return current!.revision;
    }
    final revision = current?.revision ?? 0;
    if (revision != baseRevision) throw CloudConflict(current);
    document = CloudSnapshot(revision + 1, commitId, payload, null);
    if (loseAcknowledgement) throw const SocketException('timeout');
    return revision + 1;
  }
}

void main() {
  final graph = RoadGraph.fromJson(
    jsonDecode(
      File('assets/delivery/residential_graph.json').readAsStringSync(),
    ),
  );
  late Directory directory;
  late LocalCheckpoint guest;
  late LocalCheckpoint account;
  late _Remote remote;
  late DateTime now;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('cloud-parcel');
    guest = LocalCheckpoint(directory);
    account = LocalCheckpoint(Directory('${directory.path}/account'));
    remote = _Remote();
    now = DateTime.utc(2026, 1, 1, 12);
  });
  tearDown(() => directory.deleteSync(recursive: true));

  CloudBackup backup() {
    final instance = CloudBackup(
      store: account,
      guest: guest,
      graph: graph,
      remote: remote,
      clock: () => now,
    )..foreground(false);
    addTearDown(instance.dispose);
    return instance;
  }

  DeliveryDayState save(int coins) =>
      DeliveryDayState(coins: coins, openingCoins: coins);

  test('server read and explicit choice precede first upload', () async {
    guest.save(save(80));
    final sync = backup();
    remote.rejectRead = true;
    await sync.start();
    expect(sync.failed, isTrue);
    expect(await sync.choose(useCloud: false), isFalse);
    await sync.upload(manual: true);
    expect(account.hasSnapshot, isFalse);
    expect(remote.attempts, isEmpty);

    remote
      ..rejectRead = false
      ..document = CloudSnapshot(
        1,
        'existing',
        LocalCheckpoint.encode(save(120)),
        now,
      );
    await sync.inspect();
    expect(sync.offeredSave?.coins, 120);
    expect(sync.localSummary?.coins, 80);
    expect(await sync.choose(useCloud: true), isTrue);
    expect(account.load(graph).coins, 120);
    expect(guest.load(graph).coins, 80);
    expect(remote.attempts, isEmpty);
  });

  test(
    'auto uploads coalesce changes and preserve the cooldown across restart',
    () async {
      final sync = backup();
      await sync.start();
      await sync.choose(useCloud: false);
      await sync.upload();
      account
        ..save(save(60))
        ..save(save(80));
      now = now.add(const Duration(minutes: 14, seconds: 59));
      final restarted = backup();
      await restarted.start();
      await restarted.upload();
      expect(remote.attempts, hasLength(1));
      now = now.add(const Duration(seconds: 1));
      await restarted.upload();
      expect(remote.attempts, hasLength(2));
      expect(LocalCheckpoint.decode(remote.document!.payload, graph).coins, 80);
      expect(restarted.dirty, isFalse);
    },
  );

  test(
    'retries use the same commit and keep newer local progress pending',
    () async {
      final sync = backup();
      await sync.start();
      await sync.choose(useCloud: false);
      remote.loseAcknowledgement = true;
      await sync.upload();
      expect(sync.failed, isTrue);
      account.save(save(90));
      remote.loseAcknowledgement = false;
      final restarted = backup();
      await restarted.upload(manual: true);
      expect(remote.attempts, [remote.attempts.first, remote.attempts.first]);
      expect(remote.document!.revision, 1);
      expect(restarted.dirty, isTrue);
      await restarted.upload(manual: true);
      expect(remote.document!.revision, 2);
      expect(LocalCheckpoint.decode(remote.document!.payload, graph).coins, 90);
    },
  );

  test(
    'concurrent updates require a choice and archive the rejected snapshot',
    () async {
      final sync = backup();
      await sync.start();
      await sync.choose(useCloud: false);
      await sync.upload();
      account.save(save(90));
      remote.document = CloudSnapshot(
        2,
        'other',
        LocalCheckpoint.encode(save(100)),
        now,
      );
      await sync.upload(manual: true);
      expect(sync.needsChoice, isTrue);
      expect(remote.document!.revision, 2);
      expect(sync.offeredSave?.coins, 100);
      expect(await sync.choose(useCloud: true), isTrue);
      expect(account.load(graph).coins, 100);
      final rejected = File('${account.directory.path}/unselected-local.json');
      expect(
        LocalCheckpoint.decode(rejected.readAsStringSync(), graph).coins,
        90,
      );
    },
  );
}
