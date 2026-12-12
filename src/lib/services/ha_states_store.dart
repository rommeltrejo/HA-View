import 'dart:async';

/// The single Home Assistant states store, fed by [HaBridge]:
/// one snapshot when the frontend session connects, then
/// `state_changed` deltas. Faces read slices of this store
/// instead of each polling the WebView on its own timer.
///
/// Wait-for-data semantics match the old adapters: [hasAnswered]
/// stays false until the first snapshot lands, so faces show
/// loading rather than "none found" before HA answers. A
/// disconnect keeps the last states (keep-last-good) and flips
/// [connected] to false; the next snapshot replaces them.
class HaStatesStore {
  final Map<String, Map<String, dynamic>> _states = {};
  bool _answered = false;
  bool _connected = false;
  bool? _darkMode;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Fires after every snapshot, state change, and meta change.
  Stream<void> get changes => _changes.stream;

  bool get hasAnswered => _answered;
  bool get connected => _connected;
  bool? get darkMode => _darkMode;

  List<Map<String, dynamic>> get allStates => _states.values.toList();

  Map<String, dynamic>? state(String entityId) => _states[entityId];

  /// Raw state maps for the given domains, in the shape the
  /// face parsers already consume (entity_id, state,
  /// attributes, last_changed, last_updated).
  List<Map<String, dynamic>> statesForDomains(Set<String> domains) {
    return _states.values
      .where((s) => domains.contains(_domainOf(s)))
      .toList();
  }

  List<Map<String, dynamic>> statesWithPrefix(String prefix) {
    return _states.values
      .where((s) => (s['entity_id'] as String? ?? '').startsWith(prefix))
      .toList();
  }

  static String _domainOf(Map<String, dynamic> state) {
    final id = state['entity_id'];
    if (id is! String) return '';
    final dot = id.indexOf('.');
    return dot <= 0 ? '' : id.substring(0, dot);
  }

  void applySnapshot(List<dynamic> states, {bool? darkMode}) {
    _states.clear();
    for (final raw in states) {
      if (raw is Map) {
        final state = raw.cast<String, dynamic>();
        final id = state['entity_id'];
        if (id is String) _states[id] = state;
      }
    }
    _answered = true;
    _connected = true;
    _darkMode = darkMode;
    _notify();
  }

  void applyStateChanged(String entityId, Map<String, dynamic>? newState) {
    if (newState == null) {
      _states.remove(entityId);
    } else {
      _states[entityId] = newState;
    }
    _notify();
  }

  void applyMeta({required bool connected, bool? darkMode}) {
    if (_connected == connected && _darkMode == darkMode) return;
    _connected = connected;
    _darkMode = darkMode;
    _notify();
  }

  /// The WebView went away (retry, address change): the session
  /// is disconnected, but the last states stay on screen until
  /// the new session's snapshot replaces them.
  void markDisconnected() {
    if (!_connected) return;
    _connected = false;
    _notify();
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  void dispose() {
    _changes.close();
  }
}
