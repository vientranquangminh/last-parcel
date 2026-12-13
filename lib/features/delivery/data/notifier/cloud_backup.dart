import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../model/road_graph.dart';
import '../../../../common/utils/game_diagnostics.dart';
import '../repository/cloud_snapshot.dart';
import '../repository/local_checkpoint.dart';
import '../state/delivery_day_state.dart';

class CloudBackup extends ChangeNotifier {
  CloudBackup({
    required this.store,
    required this.guest,
    required this.graph,
    required this.remote,
    DateTime Function()? clock,
    this.deletionPending = _defaultDeletionPending,
  }) : _clock = clock ?? DateTime.now {
    if (_metadata.existsSync()) {
      try {
        _ledger =
            jsonDecode(_metadata.readAsStringSync()) as Map<String, dynamic>;
      } on FormatException {
        _ledger = {};
      } on TypeError {
        _ledger = {};
      }
    }
  }

  static bool _defaultDeletionPending() => false;

  final bool Function() deletionPending;
  static const interval = Duration(minutes: 15);
  final LocalCheckpoint store;
  final LocalCheckpoint guest;
  final RoadGraph graph;
  final CloudSnapshots remote;
  final DateTime Function() _clock;
  Map<String, dynamic> _ledger = {};
  File get _metadata => File('${store.directory.path}/cloud.json');
  Timer? _timer;
  bool _disposed = false;
  bool _busy = false;
  bool _foreground = true;
  bool get busy => _busy;
  bool needsChoice = false;
  bool failed = false;
  bool needsUpdate = false;
  CloudSnapshot? server;
  DeliveryDayState? offeredSave;
  DeliveryDayState? _localSummary;
  DeliveryDayState? get localSummary => _localSummary;
  DateTime? get lastSync => _time('lastSync');
  DateTime? _time(String key) =>
      DateTime.tryParse(_ledger[key] as String? ?? '');
  bool get ready => store.hasSnapshot;
  bool get needsInspection =>
      _ledger['revision'] == null || (store.recovered && !needsChoice);
  DateTime? _retryAfter;
  int _failures = 0;
  bool get dirty =>
      ready && (store.payload != _ledger['ack'] || _ledger['pending'] != null);

  void _setLedger(Map<String, dynamic> next) {
    store.directory.createSync(recursive: true);
    File('${_metadata.path}.tmp')
      ..writeAsStringSync(jsonEncode(next), flush: true)
      ..renameSync(_metadata.path);
    _ledger = next;
  }

  Future<void> start() async {
    if (deletionPending()) return;
    if (!ready || needsInspection) {
      await inspect();
    } else {
      checkpointChanged();
    }
  }

  Future<void> inspect() => _run(() async {
    final snapshot = await remote.read();
    if (_disposed) return;
    _showChoice(snapshot);
  });

  void _showChoice(CloudSnapshot? snapshot) {
    final decoded = snapshot == null
        ? null
        : LocalCheckpoint.decode(snapshot.payload, graph);
    final candidate = ready ? store : guest;
    try {
      _localSummary = candidate.hasSnapshot ? candidate.load(graph) : null;
    } on Exception {
      _localSummary = null;
    }
    server = snapshot;
    offeredSave = decoded;
    needsChoice = true;
  }

  Future<bool> choose({required bool useCloud}) async {
    if (!needsChoice || _busy) return false;
    var applied = false;
    await _run(() async {
      final snapshot = server;
      if (useCloud) {
        if (snapshot == null) return;
        final previous = store.payload;
        if (previous != null && previous != snapshot.payload) {
          File('${store.directory.path}/unselected-local.json')
              .writeAsStringSync(previous, flush: true);
        }
        store.writePayload(snapshot.payload);
      } else {
        if (snapshot != null) {
          store.directory.createSync(recursive: true);
          File('${store.directory.path}/unselected-cloud.json')
              .writeAsStringSync(snapshot.payload, flush: true);
        }
        if (store.recovered) {
          store.save(store.load(graph));
        }
        if (!ready) {
          final state = guest.hasSnapshot
              ? guest.load(graph)
              : DeliveryDayState();
          store.save(state);
        }
      }
      _setLedger({
        'revision': snapshot?.revision ?? 0,
        if (useCloud) 'ack': snapshot!.payload,
        if (useCloud) 'lastSync': snapshot!.updatedAt?.toIso8601String(),
        if (_ledger['lastAuto'] != null) 'lastAuto': _ledger['lastAuto'],
      });
      needsChoice = false;
      applied = true;
    });
    return applied;
  }

  void foreground(bool value) {
    _foreground = value;
    checkpointChanged();
  }

  void checkpointChanged() {
    _timer?.cancel();
    if (_disposed) return;
    notifyListeners();
    if (deletionPending() ||
        !_foreground ||
        _busy ||
        needsChoice ||
        needsInspection ||
        needsUpdate ||
        !dirty) {
      return;
    }
    final last = _time('lastAuto');
    var wait = last == null
        ? Duration.zero
        : last.add(interval).difference(_clock());
    final retry = _retryAfter?.difference(_clock());
    if (retry != null && retry > wait) wait = retry;
    _timer = Timer(
      wait.isNegative ? Duration.zero : wait,
      () => unawaited(upload()),
    );
  }

  Future<void> upload({bool manual = false}) => _run(() async {
    if (!ready || needsChoice || needsInspection || needsUpdate || !dirty) {
      return;
    }
    final now = _clock();
    final last = _time('lastAuto');
    if (!manual && last != null && now.difference(last) < interval) return;
    final random = Random.secure();
    final existing = _ledger['pending'] as Map<String, dynamic>?;
    final pending =
        existing ??
        {
          'payload': store.payload!,
          'id': base64UrlEncode(List.generate(18, (_) => random.nextInt(256))),
        };
    _setLedger({
      ..._ledger,
      'pending': pending,
      'lastAuto': now.toIso8601String(),
    });
    try {
      final payload = pending['payload'] as String;
      final revision = await remote.write(
        _ledger['revision'] as int,
        pending['id'] as String,
        payload,
      );
      if (_disposed) return;
      GameDiagnostics.event('cloud_sync_result', {'status': 'saved'});
      _setLedger({
        ..._ledger,
        'revision': revision,
        'ack': payload,
        'pending': null,
        'lastSync': _clock().toIso8601String(),
      });
    } on CloudConflict catch (conflict) {
      if (_disposed) return;
      _showChoice(conflict.remote);
      GameDiagnostics.event('cloud_conflict', const {});
    }
  });

  Future<void> _run(Future<void> Function() operation) async {
    if (_busy || _disposed || deletionPending()) return;
    _busy = true;
    failed = false;
    checkpointChanged();
    try {
      await operation();
      _failures = 0;
      _retryAfter = null;
    } on UnsupportedCheckpoint {
      needsUpdate = true;
    } on Exception {
      failed = true;
      _failures++;
      _retryAfter = _clock().add(
        Duration(seconds: 30 * (1 << min(_failures, 4)) + Random().nextInt(15)),
      );
    } finally {
      _busy = false;
      checkpointChanged();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
