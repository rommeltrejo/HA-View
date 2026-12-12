import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/media_controller.dart';
import 'package:ha_view/services/media_data.dart';
import 'package:ha_view/services/ha_media_adapter.dart';
import 'package:ha_view/services/ha_states_store.dart';

import 'fake_bridge_transport.dart';

void main() {
  group('Media seek', () {
    MediaPlayerEntity player({double? duration, double? position}) =>
        MediaPlayerEntity(
          entityId: 'media_player.living_room',
          name: 'Living Room',
          state: 'playing',
          mediaTitle: 'Song',
          mediaPosition: position ?? 30,
          mediaDuration: duration,
          sourceList: const [],
        );

    test('seekControl clamps and returns null without a duration', () {
      expect(seekControl(player(duration: 300), 400)?.seekPosition, 300);
      expect(seekControl(player(duration: 300), -10)?.seekPosition, 0);
      expect(seekControl(player(duration: 300), 120)?.service, 'media_seek');
      expect(seekControl(player(), 120), isNull);
    });

    test('controller seekTo updates position and sends media_seek', () {
      final controller = MediaController();
      MediaControl? sent;
      controller.onControl = (control) => sent = control;
      controller.setPlayers([player(duration: 300, position: 30)]);
      controller.seekTo(150);
      expect(controller.selected?.mediaPosition, 150);
      expect(sent?.service, 'media_seek');
      expect(sent?.seekPosition, 150);
    });

    test('media adapter control sends seek_position for media_seek',
        () async {
      final transport = FakeBridgeTransport();
      final store = HaStatesStore();
      final bridge = await testBridge(transport, store);
      final adapter = HaMediaAdapter(store: store, bridge: bridge);
      final seek = adapter.control(
        const MediaControl(
          service: 'media_seek',
          entityId: 'media_player.living_room',
          seekPosition: 150,
        ),
      );
      final script = transport.scriptContaining('callService');
      expect(script, contains('media_seek'));
      expect(script, contains('seek_position'));
      expect(script, contains('150'));
      transport.respondLast('callService', null);
      await seek;
      adapter.dispose();
      bridge.detach();
      store.dispose();
    });
  });
}
