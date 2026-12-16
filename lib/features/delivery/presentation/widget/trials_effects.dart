import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

enum TrialEffect { tap, load, dispatch, coin }

class TrialsEffects {
  final _pools = <TrialEffect, Future<AudioPool?>>{};
  final _lastPlayed = <TrialEffect, Duration>{};
  final _clock = Stopwatch()..start();
  bool enabled = false;
  bool _disposed = false;

  void play(TrialEffect effect) {
    if (!enabled || _disposed) return;
    final now = _clock.elapsed;
    final last = _lastPlayed[effect];
    if (last != null && now - last < const Duration(milliseconds: 65)) return;
    _lastPlayed[effect] = now;
    unawaited(_play(effect));
  }

  Future<void> _play(TrialEffect effect) async {
    try {
      final pool = await _pools.putIfAbsent(effect, () => _prepare(effect));
      if (enabled && !_disposed && pool != null) {
        await pool.start(volume: .72);
      }
    } on Exception {
      // Audio availability must not interrupt the action that played it.
    }
  }

  Future<AudioPool?> _prepare(TrialEffect effect) async {
    try {
      return await AudioPool.createFromAsset(
        path: 'audio/effects/${effect.name}.wav',
        maxPlayers: 2,
      );
    } on Exception {
      return null;
    }
  }

  void dispose() {
    _disposed = true;
    for (final pending in _pools.values) {
      unawaited(
        pending.then((pool) async {
          try {
            await pool?.dispose();
          } on Exception {
            // The platform may have released its players on backgrounding.
          }
        }),
      );
    }
  }
}

class TrialSoundScope extends InheritedWidget {
  const TrialSoundScope({
    super.key,
    required this.effects,
    required super.child,
  });

  final TrialsEffects effects;

  static TrialsEffects? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TrialSoundScope>()?.effects;

  static VoidCallback? tap(
    BuildContext context,
    VoidCallback? action, {
    TrialEffect effect = TrialEffect.tap,
  }) {
    if (action == null) return null;
    return () {
      of(context)?.play(effect);
      action();
    };
  }

  @override
  bool updateShouldNotify(TrialSoundScope oldWidget) =>
      effects != oldWidget.effects;
}
