import 'dart:async';

import 'ha_states_store.dart';

/// The Home Assistant frontend session state, from the shared
/// states store: authenticated means the bridge holds a
/// connected frontend session. Before sign-in (HA's own login
/// page) there is no connected session, so this reports false.
class HaAuthAdapter {
  HaAuthAdapter({required this.store});

  final HaStatesStore store;

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  StreamSubscription<void>? _subscription;
  bool? _lastValue;
  bool _started = false;

  /// Emits whenever the authenticated state changes.
  Stream<bool> get stream => _controller.stream;

  void start() {
    if (_started) return;
    _started = true;
    _subscription = store.changes.listen((_) => _emit());
    _emit();
  }

  /// Emits the current state if it changed and returns it.
  Future<bool> checkNow() async {
    _emit();
    return store.connected;
  }

  void _emit() {
    final authenticated = store.connected;
    if (authenticated != _lastValue) {
      _lastValue = authenticated;
      if (!_controller.isClosed) _controller.add(authenticated);
    }
  }

  void dispose() {
    _started = false;
    _subscription?.cancel();
    _subscription = null;
    _controller.close();
  }
}
