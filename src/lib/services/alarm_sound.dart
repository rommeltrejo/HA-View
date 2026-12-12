// The alarm tone, played in a loop while an alarm fires with
// the app open. The tone itself is the bundled asset
// (assets/sounds/alarm_tone.wav); playback errors are logged
// and the visual alert still shows.
//
// The player is injectable so tests can use a fake: the real
// player (audioplayers) talks to platform channels.

import 'package:audioplayers/audioplayers.dart';
import 'app_log.dart';

/// The narrow playback contract the alarm sound needs.
abstract class SoundPlayer {
  Future<void> playLoop(String assetPath);
  Future<void> stop();
}

/// The production player: audioplayers, looping the asset.
class AudioPlayersSoundPlayer implements SoundPlayer {
  AudioPlayer? _player;

  @override
  Future<void> playLoop(String assetPath) async {
    final player = _player ??= AudioPlayer();
    await player.setReleaseMode(ReleaseMode.loop);
    await player.play(AssetSource(assetPath));
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
  }
}

/// Owns the firing tone: start loops it, stop silences it.
/// Start is idempotent; stop with nothing playing is a no-op.
/// Playback failures never throw — a silent visual alert is
/// better than a crash.
class AlarmSound {
  AlarmSound({SoundPlayer? player})
      : _player = player ?? AudioPlayersSoundPlayer();

  final SoundPlayer _player;
  bool _playing = false;
  bool _starting = false;

  /// True while the tone is (supposed to be) looping.
  bool get isPlaying => _playing;

  static const String assetPath = 'sounds/alarm_tone.wav';

  /// Starts the loop. Idempotent; a failed start (audio
  /// blocked, no device) leaves [_playing] false so the next
  /// tick retries instead of assuming the tone is playing.
  Future<void> start() async {
    if (_playing || _starting) return;
    _starting = true;
    try {
      await _player.playLoop(assetPath);
      _playing = true;
    } catch (e) {
      AppLog.error('alarm', 'alarm tone failed to start', e);
      // Audio blocked (web autoplay, no audio device...):
      // the visual alert still shows, and the caller retries.
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    if (!_playing) return;
    _playing = false;
    try {
      await _player.stop();
    } catch (e) {
      AppLog.warn('alarm', 'alarm tone failed to stop', e);}
  }
}
