import 'dart:async';

import 'ha_states_store.dart';
import 'store_slice_emitter.dart';

/// Raw entity states for the faces that share one states read
/// (Find My, Doorbell, Safety): person, device_tracker, and
/// binary_sensor entities from the shared states store, as raw
/// state maps so each controller normalizes with its own
/// rules. Last-changed/last-updated ride along because those
/// faces show "last seen/changed".
class HaEntityAdapter {
  HaEntityAdapter({required HaStatesStore store})
    : _emitter = SliceEmitter<List<Map<String, dynamic>>>(
        store: store,
        rawSlice: () => store.statesForDomains(const {
          'person',
          'device_tracker',
          'binary_sensor',
        }),
        parse: (raw) => raw,
      );

  final SliceEmitter<List<Map<String, dynamic>>> _emitter;

  Stream<List<Map<String, dynamic>>> get stream => _emitter.stream;

  void start() => _emitter.start();

  Future<List<Map<String, dynamic>>> checkNow() async {
    return _emitter.emit(force: true) ?? const [];
  }

  void dispose() => _emitter.dispose();
}
