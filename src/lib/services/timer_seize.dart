import 'dart:async';

import 'face_controller.dart';
import 'timer_controller.dart';
import 'timer_data.dart';

/// Timer seize: when a timer becomes active or paused, arm a 3-second
/// delay, then show the Timer face on its own. When no live timer
/// remains and the face was seized, return to the face that was
/// showing before the seize.
///
/// Steady states do not re-arm, and a manually opened Timer face is
/// not force-returned — only a seized face returns. A pinned face
/// does not block the seize: Timer is the one face that seizes
/// regardless (old flip-triggered re-present was timer-only).
class TimerSeize {
  TimerSeize({
    required this.faces,
    required this.timers,
  }) {
    timers.addListener(_onTimersChanged);
  }

  final FaceController faces;
  final TimerController timers;

  static const seizeDelay = Duration(seconds: 3);

  bool enabled = true;
  Duration delay = seizeDelay;

  bool _prevActive = false;
  bool _prevPaused = false;
  Timer? _armTimer;
  bool _seized = false;
  String? _returnId;

  bool get seized => _seized;

  void _onTimersChanged() {
    final nextActive = timers.hasActive;
    final nextPaused = timers.hasPaused;
    final arm = shouldArmSeize(
      prevActive: _prevActive,
      prevPaused: _prevPaused,
      nextActive: nextActive,
      nextPaused: nextPaused,
    );
    _prevActive = nextActive;
    _prevPaused = nextPaused;
    if (arm && enabled) {
      _armTimer?.cancel();
      _armTimer = Timer(delay, () {
        if (!timers.hasLive) return;
        if (faces.currentId == 'timer') return;
        _returnId = faces.currentId;
        _seized = true;
        faces.goToFace('timer');
      });
    }
    if (!timers.hasLive && timers.finished.isEmpty && _seized) {
      _seized = false;
      final returnId = _returnId;
      _returnId = null;
      if (returnId == null || returnId == 'ha') {
        faces.goToHa();
      } else {
        faces.goToFace(returnId);
      }
    }
  }

  void dispose() {
    _armTimer?.cancel();
    timers.removeListener(_onTimersChanged);
  }
}
