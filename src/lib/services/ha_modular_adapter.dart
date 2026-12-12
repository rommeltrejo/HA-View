import 'dart:async';

import 'app_log.dart';
import 'ha_bridge.dart';
import 'ha_states_store.dart';
import 'home_modular_data.dart';
import 'store_slice_emitter.dart';

/// Home Modular entities (light, fan, lock, climate, camera,
/// scene, cover) from the shared states store: thermostat
/// tile, accessory tiles, and the camera tile all come from
/// one slice.
class HaModularAdapter {
  HaModularAdapter({required HaStatesStore store, required this.bridge})
    : _emitter = SliceEmitter<ModularSnapshot>(
        store: store,
        rawSlice: () => store.statesForDomains(const {
          'light',
          'fan',
          'lock',
          'climate',
          'camera',
          'scene',
          'cover',
        }),
        parse: normalizeModular,
      );

  final HaBridge bridge;
  final SliceEmitter<ModularSnapshot> _emitter;

  Stream<ModularSnapshot> get stream => _emitter.stream;

  void start() => _emitter.start();

  Future<ModularSnapshot> checkNow() async {
    return _emitter.emit(force: true) ?? normalizeModular(const []);
  }

  /// Calls a modular control service for one entity. The
  /// temperature argument is included only for climate
  /// set_temperature.
  Future<void> control(ModularControl control) async {
    try {
      await bridge.callService(
        control.domain,
        control.service,
        data: control.temperature == null
            ? const {}
            : {'temperature': control.temperature},
        target: {'entity_id': control.entityId},
      );
    } on HaBridgeException catch (e) {
      AppLog.warn('modular', 'control ${control.service} failed', e);
    }
  }

  void dispose() => _emitter.dispose();
}
