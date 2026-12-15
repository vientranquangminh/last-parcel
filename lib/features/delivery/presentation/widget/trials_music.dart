import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

class TrialsMusic {
  AudioPlayer? _player;
  Future<void> _operation = Future.value();
  bool _wanted = false;
  bool _prepared = false;
  bool _disposed = false;

  void update({required bool playing}) {
    _wanted = playing;
    _operation = _operation.then((_) async {
      if (_disposed || (!_wanted && _player == null)) return;
      try {
        final player = _player ??= AudioPlayer()..positionUpdater = null;
        if (!_wanted) {
          if (player.state == PlayerState.playing) await player.pause();
          return;
        }
        if (player.state == PlayerState.playing) return;
        if (!_prepared) {
          await player.setReleaseMode(ReleaseMode.loop);
          await player.setVolume(.38);
          await player.setSource(AssetSource('audio/around-the-block.m4a'));
          _prepared = true;
        }
        if (_wanted && !_disposed) await player.resume();
      } on MissingPluginException {
        // Background music is optional on hosts without the platform player.
      } on Exception {
        // A later interaction can retry playback if audio is unavailable.
      }
    });
  }

  void dispose() {
    _disposed = true;
    _wanted = false;
    _operation = _operation.then((_) async {
      try {
        await _player?.dispose();
      } on Exception {
        // A player that could not initialize has no active playback.
      }
    });
  }
}
