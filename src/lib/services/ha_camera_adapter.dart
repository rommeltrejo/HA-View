import 'dart:async';
import 'app_clock.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'ha_bridge.dart';
import 'ha_states_store.dart';
import 'home_camera_data.dart';
import 'store_slice_emitter.dart';

/// Camera entities from the shared states store, plus live
/// thumbnails fetched inside the HA WebView through the
/// bridge: the fetch uses the WebView's same-origin session,
/// which Flutter's image loader cannot share, and the bridge
/// downscales to 480px wide on a canvas. A failed fetch keeps
/// the last snapshot; it never overwrites a good thumbnail
/// with null.
///
/// Snapshots only run while [snapshotsEnabled] is true (the
/// Home Camera face is visible) and only for the targets the
/// HA face supplies from the current camera list. Fetches are
/// throttled to at most one attempt per camera per
/// [snapshotInterval].
class HaCameraAdapter {
  HaCameraAdapter({
    required HaStatesStore store,
    required this.bridge,
    this.snapshotInterval = const Duration(seconds: 15),
    this._clock = const SystemClock(),
  }) : _emitter = SliceEmitter<List<CameraEntity>>(
         store: store,
         rawSlice: () => store.statesWithPrefix('camera.'),
         parse: (raw) => parseCameraStates(jsonEncode(raw)),
       );

  final HaBridge bridge;
  final AppClock _clock;
  final Duration snapshotInterval;
  final SliceEmitter<List<CameraEntity>> _emitter;

  /// True only while the Home Camera face is visible.
  bool snapshotsEnabled = false;

  final StreamController<Map<String, Uint8List>> _snapshotController =
      StreamController<Map<String, Uint8List>>.broadcast();

  Stream<List<CameraEntity>> get stream => _emitter.stream;

  /// Newly fetched thumbnails per camera (merged, never
  /// replaced, by the controller, so a failed fetch keeps the
  /// last good one).
  Stream<Map<String, Uint8List>> get snapshotStream =>
      _snapshotController.stream;

  Map<String, String> _snapshotTargets = {};
  final Map<String, DateTime> _lastSnapshotAttempt = {};
  Timer? _snapshotTimer;

  void setSnapshotTargets(Map<String, String> targets) {
    _snapshotTargets = Map.of(targets);
  }

  void start() {
    _emitter.start();
    _snapshotTimer ??= Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(kickSnapshots()),
    );
    unawaited(kickSnapshots());
  }

  Future<List<CameraEntity>> checkNow() async {
    final cameras = _emitter.emit(force: true) ?? const <CameraEntity>[];
    await kickSnapshots();
    return cameras;
  }

  /// Fetches due snapshots (throttled per camera) and emits
  /// any newly fetched thumbnails. A no-op when snapshots are
  /// disabled, when there are no targets, or when no camera
  /// is due.
  Future<Map<String, Uint8List>> kickSnapshots() async {
    if (!snapshotsEnabled || _snapshotTargets.isEmpty) return {};
    final now = _clock.now();
    final due = <String, String>{};
    _snapshotTargets.forEach((id, picture) {
      final last = _lastSnapshotAttempt[id];
      if (last == null || now.difference(last) >= snapshotInterval) {
        due[id] = picture;
      }
    });
    if (due.isEmpty) return {};
    for (final id in due.keys) {
      _lastSnapshotAttempt[id] = now;
    }
    final fetched = <String, String>{};
    await Future.wait(
      due.entries.map((entry) async {
        final dataUrl = await bridge.fetchSnapshot(entry.value);
        if (dataUrl != null) fetched[entry.key] = dataUrl;
      }),
    );
    if (fetched.isEmpty) return {};
    final parsed = parseSnapshotMap(jsonEncode(fetched));
    if (parsed.isNotEmpty && !_snapshotController.isClosed) {
      _snapshotController.add(parsed);
    }
    return parsed;
  }

  void dispose() {
    _snapshotTimer?.cancel();
    _snapshotTimer = null;
    _emitter.dispose();
    _snapshotController.close();
  }
}
