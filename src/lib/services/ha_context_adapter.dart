import 'dart:async';
import 'dart:convert';

import 'ha_states_store.dart';

/// Entity states for state-based face rules, sampled from the
/// shared states store: only the entity ids the current
/// policy needs, as entity_id to state string.
///
/// Samples re-emit every 10 seconds, under the policy's
/// 15-second sample freshness, so a matching rule keeps
/// applying while Home Assistant stays connected. A
/// disconnected store yields an empty sample, which the
/// policy treats as no match — never as a stale match,
/// because the evaluator stamps samples on arrival.
class HaContextAdapter {
  HaContextAdapter({
    required this.store,
    required this.idsProvider,
    this.interval = const Duration(seconds: 10),
  });

  final HaStatesStore store;

  /// The entity ids the current policy needs, read fresh on
  /// every sample so a policy edit takes effect immediately.
  final List<String> Function() idsProvider;
  final Duration interval;

  final StreamController<Map<String, String>> _controller =
      StreamController<Map<String, String>>.broadcast();
  StreamSubscription<void>? _subscription;
  Timer? _timer;
  String? _lastEncoded;
  bool _started = false;

  Stream<Map<String, String>> get stream => _controller.stream;

  Map<String, String> _sample() {
    if (!store.connected) return const {};
    final sample = <String, String>{};
    for (final id in idsProvider()) {
      final state = store.state(id)?['state'];
      if (state is String) sample[id] = state;
    }
    return sample;
  }

  void start() {
    if (_started) return;
    _started = true;
    _subscription = store.changes.listen((_) => _emit());
    _timer = Timer.periodic(interval, (_) => _emit(force: true));
    _emit(force: true);
  }

  Future<Map<String, String>> checkNow() async {
    _emit(force: true);
    return _sample();
  }

  void _emit({bool force = false}) {
    final sample = _sample();
    final encoded = jsonEncode(sample);
    if (!force && encoded == _lastEncoded) return;
    _lastEncoded = encoded;
    if (!_controller.isClosed) _controller.add(sample);
  }

  void dispose() {
    _started = false;
    _subscription?.cancel();
    _subscription = null;
    _timer?.cancel();
    _timer = null;
    _controller.close();
  }
}
