import 'dart:async';
import 'dart:convert';

import 'app_log.dart';
import 'ha_bridge.dart';
import 'ha_states_store.dart';
import 'store_slice_emitter.dart';
import 'timer_data.dart';

/// Timer entities from the shared states store (the bridge
/// pushes `state_changed`, so countdowns update the moment HA
/// changes them), with controls sent back through the bridge.
/// The face still counts down locally from finishes_at between
/// HA updates.
class HaTimerAdapter {
  HaTimerAdapter({required HaStatesStore store, required this.bridge})
    : _emitter = SliceEmitter<List<TimerEntity>>(
        store: store,
        rawSlice: () => store.statesWithPrefix('timer.'),
        parse: (raw) => parseTimerStates(jsonEncode(raw)),
      );

  final HaBridge bridge;
  final SliceEmitter<List<TimerEntity>> _emitter;

  Stream<List<TimerEntity>> get stream => _emitter.stream;

  void start() => _emitter.start();

  Future<List<TimerEntity>> checkNow() async {
    return _emitter.emit(force: true) ?? const [];
  }

  /// Calls a timer control service (pause / start / cancel)
  /// for one entity.
  Future<void> control(String service, String entityId) async {
    try {
      await bridge.callService(
        'timer',
        service,
        target: {'entity_id': entityId},
      );
    } on HaBridgeException catch (e) {
      AppLog.warn('timer', 'control $service failed', e);
    }
  }

  /// Starts a timer on an idle entity for a duration, for the
  /// app's own "New timer" control.
  Future<void> startTimer(String entityId, int durationSeconds) async {
    try {
      await bridge.callService(
        'timer',
        'start',
        data: {'duration': formatServiceDuration(durationSeconds)},
        target: {'entity_id': entityId},
      );
    } on HaBridgeException catch (e) {
      AppLog.warn('timer', 'start failed', e);
    }
  }

  void dispose() => _emitter.dispose();
}
