import 'dart:async';
import 'dart:convert';

import 'ha_states_store.dart';

/// Emits a parsed slice of [HaStatesStore] whenever the slice
/// actually changes. This is the shared core the eleven old
/// adapters each reimplemented: emit nothing until HA has
/// answered (no "none found" flash before load), keep the last
/// slice when nothing changed, and re-emit on demand.
class SliceEmitter<T> {
  SliceEmitter({
    required this.store,
    required this.rawSlice,
    required this.parse,
  });

  final HaStatesStore store;

  /// The raw state maps for this slice, read fresh each emit.
  final List<Map<String, dynamic>> Function() rawSlice;

  /// Parses raw maps into the face's entity type.
  final T Function(List<Map<String, dynamic>> raw) parse;

  final StreamController<T> _controller = StreamController<T>.broadcast();
  StreamSubscription<void>? _subscription;
  String? _lastEncoded;
  T? _last;

  Stream<T> get stream => _controller.stream;

  /// The last emitted slice, or null before HA answered.
  T? get last => _last;

  void start() {
    _subscription ??= store.changes.listen((_) => emit());
    emit();
  }

  /// Emits the current slice if HA has answered and the slice
  /// changed (or [force] is set). Returns the last slice.
  T? emit({bool force = false}) {
    if (!store.hasAnswered) return _last;
    final raw = rawSlice();
    final encoded = jsonEncode(raw);
    if (!force && encoded == _lastEncoded) return _last;
    _lastEncoded = encoded;
    _last = parse(raw);
    if (!_controller.isClosed) _controller.add(_last as T);
    return _last;
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _controller.close();
  }
}
