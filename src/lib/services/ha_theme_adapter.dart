import 'dart:async';

import 'app_log.dart';
import 'ha_bridge.dart';
import 'ha_states_store.dart';

/// Home Assistant's effective theme (`hass.themes.darkMode`),
/// from the shared states store: true when HA is in dark
/// mode, false in light mode, null when HA is unavailable or
/// reports no mode.
class HaThemeAdapter {
  HaThemeAdapter({required this.store, required this.bridge});

  final HaStatesStore store;
  final HaBridge bridge;

  final StreamController<bool?> _controller =
      StreamController<bool?>.broadcast();
  StreamSubscription<void>? _subscription;
  bool? _lastValue;
  bool _hasValue = false;
  bool _started = false;

  /// Emits whenever the reported HA mode changes, including
  /// to null.
  Stream<bool?> get stream => _controller.stream;

  void start() {
    if (_started) return;
    _started = true;
    _subscription = store.changes.listen((_) => _emit());
    _emit();
  }

  Future<bool?> checkNow() async {
    _emit();
    return store.darkMode;
  }

  void _emit() {
    final value = store.darkMode;
    if (!_hasValue || value != _lastValue) {
      _hasValue = true;
      _lastValue = value;
      if (!_controller.isClosed) _controller.add(value);
    }
  }

  /// Pushes a manual theme choice back to Home Assistant:
  /// `frontend.set_theme` with the default theme. This only
  /// moves dashboards whose profile theme is Backend-selected
  /// in Home Assistant; it is not a per-dashboard theme change.
  Future<void> pushTheme({required bool dark}) async {
    try {
      await bridge.callService(
        'frontend',
        'set_theme',
        data: {'name': 'default', 'mode': dark ? 'dark' : 'light'},
      );
    } on HaBridgeException catch (e) {
      AppLog.warn('theme', 'push to HA failed', e);
    }
  }

  void dispose() {
    _started = false;
    _subscription?.cancel();
    _subscription = null;
    _controller.close();
  }
}
