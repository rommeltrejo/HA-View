import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/alarm_sound.dart';

class _FakePlayer implements SoundPlayer {
  final played = <String>[];
  var stops = 0;
  var failNextPlay = false;

  @override
  Future<void> playLoop(String assetPath) async {
    if (failNextPlay) {
      failNextPlay = false;
      throw StateError('no audio device');
    }
    played.add(assetPath);
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

void main() {
  group('AlarmSound', () {
    test('start loops the bundled tone once, stop silences it', () async {
      final player = _FakePlayer();
      final sound = AlarmSound(player: player);
      await sound.start();
      expect(sound.isPlaying, isTrue);
      expect(player.played, [AlarmSound.assetPath]);
      await sound.start();
      expect(player.played, [AlarmSound.assetPath]);
      await sound.stop();
      expect(sound.isPlaying, isFalse);
      expect(player.stops, 1);
      await sound.stop();
      expect(player.stops, 1);
    });

    test('a failed start never throws and retries later', () async {
      final player = _FakePlayer()..failNextPlay = true;
      final sound = AlarmSound(player: player);
      await sound.start();
      expect(sound.isPlaying, isFalse);
      expect(player.played, isEmpty);
      await sound.start();
      expect(sound.isPlaying, isTrue);
      expect(player.played, [AlarmSound.assetPath]);
    });
  });
}
