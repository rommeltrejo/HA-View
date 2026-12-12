import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/media_data.dart';

MediaPlayerEntity _player(String id, String state) => MediaPlayerEntity(
      entityId: id,
      name: id,
      state: state,
      sourceList: const [],
    );

void main() {
  test('selected defaults to first playing player, user pick survives polls', () {
    final controller = MediaController();
    controller.setPlayers([
      _player('media_player.b', 'idle'),
      _player('media_player.a', 'playing'),
    ]);
    expect(controller.selected!.entityId, 'media_player.a');
    controller.selectPlayer('media_player.b');
    controller.setPlayers([
      _player('media_player.b', 'idle'),
      _player('media_player.a', 'playing'),
    ]);
    expect(controller.selected!.entityId, 'media_player.b');
    controller.setPlayers([_player('media_player.a', 'playing')]);
    expect(controller.selected!.entityId, 'media_player.a');
  });

  test('playPause optimistically flips state and emits the control', () {
    final controller = MediaController();
    MediaControl? sent;
    controller.onControl = (control) => sent = control;
    controller.setPlayers([_player('media_player.a', 'playing')]);
    controller.playPause();
    expect(controller.selected!.state, 'paused');
    expect(sent!.service, 'media_pause');
  });
}
