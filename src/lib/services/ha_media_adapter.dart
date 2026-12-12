import 'dart:async';
import 'dart:convert';

import 'app_log.dart';
import 'ha_bridge.dart';
import 'ha_states_store.dart';
import 'media_data.dart';
import 'store_slice_emitter.dart';

/// Media player entities from the shared states store: the
/// playing-players list and the selected player's now-playing
/// data all come from one slice. Playback stays in HA; the
/// face mirrors state and sends service calls through the
/// bridge.
class HaMediaAdapter {
  HaMediaAdapter({required HaStatesStore store, required this.bridge})
    : _emitter = SliceEmitter<List<MediaPlayerEntity>>(
        store: store,
        rawSlice: () => store.statesWithPrefix('media_player.'),
        parse: (raw) => parseMediaStates(jsonEncode(raw)),
      );

  final HaBridge bridge;
  final SliceEmitter<List<MediaPlayerEntity>> _emitter;

  Stream<List<MediaPlayerEntity>> get stream => _emitter.stream;

  void start() => _emitter.start();

  Future<List<MediaPlayerEntity>> checkNow() async {
    return _emitter.emit(force: true) ?? const [];
  }

  /// Calls a media_player control service for one entity.
  /// Volume, source, and seek position are included only for
  /// their own services, after media_data validated them.
  Future<void> control(MediaControl control) async {
    final data = switch (control.service) {
      'volume_set' => {'volume_level': control.volume},
      'select_source' => {'source': control.source},
      'media_seek' => {'seek_position': control.seekPosition},
      _ => const <String, dynamic>{},
    };
    try {
      await bridge.callService(
        'media_player',
        control.service,
        data: data,
        target: {'entity_id': control.entityId},
      );
    } on HaBridgeException catch (e) {
      AppLog.warn('media', 'control ${control.service} failed', e);
    }
  }

  void dispose() => _emitter.dispose();
}
