import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class SoundService {
  bool enabled;
  final bool _platformAudioDisabled;
  final Map<String, AudioPlayer> _players = {};

  SoundService({this.enabled = true, bool disablePlatformAudio = false})
      : _platformAudioDisabled = disablePlatformAudio;

  Future<void> _play(String assetName, {double volume = 0.85}) async {
    if (!enabled || _platformAudioDisabled) return;
    try {
      final player = _players.putIfAbsent(assetName, AudioPlayer.new);
      await player.play(
        AssetSource('sounds/$assetName'),
        mode: PlayerMode.lowLatency,
        volume: volume,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SoundService: could not play $assetName ($e)');
      }
    }
  }

  /// Pleasant chime played when the user successfully passes the Telegram gate.
  Future<void> playLogin() => _play('login_chime.wav', volume: 0.9);

  Future<void> playConnect() => _play('connect.wav', volume: 0.85);

  Future<void> playDisconnect() => _play('disconnect.wav', volume: 0.75);

  void dispose() {
    for (final p in _players.values) {
      p.dispose();
    }
    _players.clear();
  }
}
