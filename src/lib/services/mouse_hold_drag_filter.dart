import 'dart:ui';

/// Mouse click-hold-drag decision logic for face switching, plus the
/// touch long-press it replaces on scrollable faces.
///
/// Background: on scrollable faces (Calendar, Upcoming, Home Modular,
/// Home Camera) FaceNavigator has no drag recognizer, so a mouse user
/// could not drag-switch faces at all. The gesture map fills that gap
/// with click-hold-drag: hold still, then drag left/right to switch;
/// hold-release opens the chooser. Ordinary click-drag (movement
/// before the hold) stays internal — it scrolls the face, never
/// switches.
///
/// Why this replaces GestureDetector's long-press on scrollable
/// faces: that recognizer fires the chooser at 500 ms, before any
/// drag could happen, so a hold-then-drag would open the chooser
/// instead of switching faces. This machine decides the whole
/// gesture, so the two can never double-fire:
///
/// - Touch: the chooser fires at the hold moment, exactly like
///   Flutter's long-press (500 ms, still). A later release fires
///   nothing more.
/// - Mouse: the chooser fires on release, but only for a true
///   hold-release (armed, never dragged). A drag past the threshold
///   steps the face instead, once per gesture.
///
/// This class is pure logic — the widget owns the 500 ms timer and
/// calls [onHoldElapsed] when it fires — so it is unit-testable
/// without timers. It never claims a gesture: the widget drives it
/// from a passive Listener, so inner scrollables keep their events.
enum MouseHoldDragAction {
  none,
  stepForward,
  stepBack,
  openChooser,
}

class MouseHoldDragFilter {
  /// Held time that arms the gesture. Matches Flutter's long-press
  /// timeout and the HA-face bridge detector.
  static const Duration holdDuration = Duration(milliseconds: 500);

  /// Movement that still counts as "held still". Flutter's own
  /// touch slop is 18px; 10px cancelled a hold on ordinary hand
  /// jitter, which made tap-and-hold feel broken in some places.
  static const double stillThreshold = 18.0;

  /// Horizontal drag, from the press position, that switches faces.
  /// Matches the two-finger drag threshold.
  static const double dragThreshold = 48.0;

  int? _pointerId;
  bool _isMouse = false;
  double _downX = 0;
  double _downY = 0;
  bool _armed = false;
  bool _cancelled = false;
  bool _stepped = false;
  bool _movedAfterArm = false;
  bool _chooserFired = false;

  /// Whether this machine is currently tracking a pointer.
  bool get isTracking => _pointerId != null;

  /// Starts tracking a press. Returns false when another pointer is
  /// already tracked: a multi-pointer gesture cancels the hold
  /// (two-finger switching owns that gesture instead).
  bool onDown(int pointerId, {required bool isMouse, required Offset position}) {
    if (_pointerId != null) {
      _cancel();
      return false;
    }
    _pointerId = pointerId;
    _isMouse = isMouse;
    _downX = position.dx;
    _downY = position.dy;
    _armed = false;
    _cancelled = false;
    _stepped = false;
    _movedAfterArm = false;
    _chooserFired = false;
    return true;
  }

  /// Called when the hold timer fires. Arms the gesture if the
  /// pointer is still held still; for touch, the chooser fires now
  /// (long-press semantics). For mouse, the chooser waits for
  /// release, so this returns [MouseHoldDragAction.none].
  MouseHoldDragAction onHoldElapsed() {
    if (_pointerId == null || _cancelled || _armed) {
      return MouseHoldDragAction.none;
    }
    _armed = true;
    if (!_isMouse) {
      _chooserFired = true;
      return MouseHoldDragAction.openChooser;
    }
    return MouseHoldDragAction.none;
  }

  /// Feeds a move for the tracked pointer. Before the hold, any
  /// movement past the still threshold cancels the gesture
  /// (ordinary click-drag, stays internal). After the hold, a
  /// horizontal drag past the drag threshold steps once; any
  /// movement past the still threshold marks the gesture as
  /// dragged, so release no longer opens the chooser.
  MouseHoldDragAction onMove(int pointerId, Offset position) {
    if (pointerId != _pointerId || _cancelled || _stepped || _chooserFired) {
      return MouseHoldDragAction.none;
    }
    final dx = position.dx - _downX;
    final dy = position.dy - _downY;
    if (!_armed) {
      if (dx.abs() > stillThreshold || dy.abs() > stillThreshold) {
        _cancelled = true;
      }
      return MouseHoldDragAction.none;
    }
    if (dx.abs() > stillThreshold || dy.abs() > stillThreshold) {
      _movedAfterArm = true;
    }
    if (dx.abs() >= dragThreshold) {
      _stepped = true;
      return dx < 0
          ? MouseHoldDragAction.stepForward
          : MouseHoldDragAction.stepBack;
    }
    return MouseHoldDragAction.none;
  }

  /// Feeds a release for the tracked pointer. Only a mouse
  /// hold-release opens the chooser: armed, never stepped, never
  /// dragged after arming. Touch already fired at the hold moment,
  /// and unarmed or cancelled gestures fire nothing.
  MouseHoldDragAction onUp(int pointerId) {
    if (pointerId != _pointerId) return MouseHoldDragAction.none;
    final action = _isMouse &&
            _armed &&
            !_stepped &&
            !_movedAfterArm &&
            !_chooserFired
        ? MouseHoldDragAction.openChooser
        : MouseHoldDragAction.none;
    _reset();
    return action;
  }

  void onCancel(int pointerId) {
    if (pointerId != _pointerId) return;
    _reset();
  }

  void _cancel() {
    _cancelled = true;
    _pointerId = null;
  }

  void _reset() {
    _pointerId = null;
    _armed = false;
    _cancelled = false;
    _stepped = false;
    _movedAfterArm = false;
    _chooserFired = false;
  }
}
