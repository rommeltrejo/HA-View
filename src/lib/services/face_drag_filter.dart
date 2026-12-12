/// Two-finger drag decision logic for face switching.
///
/// The single-source gesture map reserves single-finger drag for
/// face-internal components (scrolling, carousels) and switches faces
/// only on a two-finger drag (touch) or two-finger scroll (trackpad,
/// handled separately via PointerScrollEvent in FaceNavigator).
///
/// This class is pure logic, no widgets, so it is unit-testable:
/// it tracks pointer positions and reports, at most once per
/// gesture, whether the face should step forward (drag left) or
/// back (drag right).
///
/// Rules:
/// - A single pointer can never trigger a step, however far it moves.
/// - Movement only counts while two or more pointers are down. When
///   a second pointer lands, all start positions are re-baselined to
///   the current positions, so movement made by the first finger
///   alone is never counted as two-finger movement.
/// - A step fires once the average horizontal displacement since the
///   re-baseline reaches [threshold]; no second step fires until
///   every pointer is lifted and a new gesture starts.
/// - Lifting a pointer mid-gesture does not re-arm the step.
class TwoFingerDragFilter {
  /// Logical pixels of average two-finger horizontal movement that
  /// count as a face-switch swipe.
  static const double threshold = 48.0;

  final Map<int, double> _startX = {};
  final Map<int, double> _currentX = {};
  bool _stepped = false;

  /// Number of pointers currently down.
  int get pointerCount => _currentX.length;

  void onPointerDown(int pointerId, double x) {
    if (_currentX.isEmpty) _stepped = false;
    if (_currentX.length == 1) {
      // Second finger landing: re-baseline the first finger so only
      // movement made while both fingers are down counts.
      for (final id in _currentX.keys) {
        _startX[id] = _currentX[id]!;
      }
    }
    _startX[pointerId] = x;
    _currentX[pointerId] = x;
  }

  /// Returns true for a forward step (drag left), false for a back
  /// step (drag right), or null when no step fires on this move.
  bool? onPointerMove(int pointerId, double x) {
    if (!_currentX.containsKey(pointerId)) return null;
    _currentX[pointerId] = x;
    if (_stepped || _currentX.length < 2) return null;
    var total = 0.0;
    for (final id in _currentX.keys) {
      total += _currentX[id]! - _startX[id]!;
    }
    final average = total / _currentX.length;
    if (average.abs() < threshold) return null;
    _stepped = true;
    return average < 0;
  }

  void onPointerUp(int pointerId) {
    _startX.remove(pointerId);
    _currentX.remove(pointerId);
    if (_currentX.isEmpty) _stepped = false;
  }

  void onPointerCancel(int pointerId) => onPointerUp(pointerId);
}
