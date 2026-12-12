import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../services/face_controller.dart';
import '../services/face_drag_filter.dart';
import '../services/mouse_hold_drag_filter.dart';

/// Gesture layer for Home faces only — never wrapped around the HA
/// app WebView, which consumes its own touches.
///
/// Gesture map:
/// - Horizontal drag → next/previous face in Home swipe order.
///   A drag that starts in the left-edge zone is NOT a face step:
///   the left-edge swipe is the back gesture, and from Home back
///   is a no-op, so an edge drag must not also step a face.
/// - Vertical drag up → Apps Drawer ([onSwipeUp]).
/// - Vertical drag down → Home ([onSwipeDown]); on a Home face this
///   is already Home, so it is a no-op, but the callback keeps the
///   map explicit and testable.
/// - Double-tap → nothing since the navigation rework: HA is an app in the
///   Apps Drawer now, not a face, so there is no HA face to
///   double-tap to. Face controls still single-tap.
/// - Long-press → nothing since the navigation rework: the chooser is gone
///   (long-press → chooser and chooser face switching were removed
///   from the app flow; the chooser screen file remains, unused).
/// - Trackpad two-finger scroll: positive deltaX steps forward
///   (natural scrolling), negative steps back
/// - Face switching by drag:
///   - A horizontal drag end with |velocity| >= 200 steps, on
///     every face. Faces with internal scroll (Calendar, Upcoming,
///     Home Modular, Home Camera) scroll vertically only, so a
///     horizontal drag was dead input there: it never scrolled
///     anything, yet it was blocked from switching, leaving
///     two-finger drag as the only exit — and two-finger drag
///     is flaky on real devices, so Home Modular trapped the user.
///     Flutter's horizontal/vertical recognizers disambiguate by
///     direction, so vertical drags still scroll the face.
///   - Two-finger drag — average horizontal movement of at least
///     [TwoFingerDragFilter.threshold] while two or more pointers
///     are down — also steps, once per gesture, as before.
///
/// Single taps pass through to the face itself (face controls and
/// face interactions, e.g. Flow ripples, are single-tap). Double-tap
/// and long-press do nothing since the navigation rework (see the header map):
/// HA and Settings are reached through the Apps Drawer, not from a
/// face gesture.
///
/// The two-finger tracker is a passive Listener: it never claims a
/// gesture, so inner scrollables still receive their own events.
///
/// Mouse click-hold-drag (scrollable faces only): a mouse press held
/// still for [MouseHoldDragFilter.holdDuration], then dragged
/// left/right past [MouseHoldDragFilter.dragThreshold], steps faces;
/// a hold-release with no drag now does nothing (it used to open
/// the chooser; the chooser is gone). The hold machine
/// replaces GestureDetector's long-press on scrollable faces,
/// deliberately: that recognizer would fire at 500 ms, before any
/// drag could happen, so a hold-then-drag would fire instead of
/// switching faces.
///
/// One step per gesture, across all paths: a drag, a two-finger
/// drag, a pan-zoom, and a hold-drag can all fire for the same
/// physical gesture, so they share [_stepOnce] and its flag, which
/// only clears when a new gesture starts.
class FaceNavigator extends StatefulWidget {
  const FaceNavigator({
    super.key,
    required this.faceController,
    required this.child,
    this.requiresTwoFingerDrag = false,
    this.onSwipeUp,
    this.onSwipeDown,
  });

  final FaceController faceController;
  final Widget child;

  /// Fired on a vertical drag up (swipe up → Apps Drawer).
  final void Function()? onSwipeUp;

  /// Fired on a vertical drag down (swipe down → Home).
  final void Function()? onSwipeDown;

  /// Width of the left-edge zone: a horizontal drag starting
  /// inside it is a back gesture, not a face step (see header).
  static const double leftEdgeWidth = 48.0;

  /// True for faces with internal scroll. When true, single-finger
  /// drags never switch faces; only two-finger drags do.
  final bool requiresTwoFingerDrag;

  @override
  State<FaceNavigator> createState() => _FaceNavigatorState();
}

class _FaceNavigatorState extends State<FaceNavigator> {
  final TwoFingerDragFilter _filter = TwoFingerDragFilter();
  final MouseHoldDragFilter _holdDrag = MouseHoldDragFilter();
  Timer? _holdTimer;

  /// Trackpad pan accumulation for the current pan-zoom gesture.
  /// Trackpad gestures arrive as PointerPanZoom on some drivers
  /// (not PointerScroll), so a trackpad swipe over a scrollable
  /// face would otherwise do nothing: the scrollable ignores a
  /// horizontal pan, and this layer never saw it. Accumulate the
  /// horizontal pan and step once per gesture at the same 48px
  /// threshold as a two-finger drag.
  double _panX = 0;
  bool _panStepped = false;

  /// True once any path has stepped for the current gesture.
  /// Cleared when a new gesture starts (first pointer down with
  /// no other pointer down, or a new pan-zoom gesture).
  bool _gestureStepped = false;
  final Set<int> _activePointers = {};

  /// X of the first pointer down of the current gesture, for the
  /// left-edge rule. -1 when no gesture is in progress.
  double _gestureStartX = -1;

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _stepOnce({required bool forward}) {
    if (_gestureStepped) return;
    _gestureStepped = true;
    widget.faceController.step(forward: forward);
  }

  void _applyHoldDragAction(MouseHoldDragAction action) {
    switch (action) {
      case MouseHoldDragAction.stepForward:
        _stepOnce(forward: true);
      case MouseHoldDragAction.stepBack:
        _stepOnce(forward: false);
      case MouseHoldDragAction.openChooser:
        // The chooser is gone. A hold-release (or a
        // touch long-press on a scrollable face, which the hold
        // machine reports the same way) is now a no-op, never a
        // navigation. The filter still reports openChooser; the
        // widget is where that destination is retired.
        break;
      case MouseHoldDragAction.none:
        break;
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_activePointers.isEmpty) {
      _gestureStepped = false;
      _gestureStartX = event.position.dx;
    }
    _activePointers.add(event.pointer);
    if (!widget.requiresTwoFingerDrag) return;
    _filter.onPointerDown(event.pointer, event.position.dx);
    _holdTimer?.cancel();
    if (_holdDrag.onDown(
      event.pointer,
      isMouse: event.kind == PointerDeviceKind.mouse,
      position: event.position,
    )) {
      _holdTimer = Timer(MouseHoldDragFilter.holdDuration, () {
        _applyHoldDragAction(_holdDrag.onHoldElapsed());
      });
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!widget.requiresTwoFingerDrag) return;
    final forward = _filter.onPointerMove(event.pointer, event.position.dx);
    if (forward != null) _stepOnce(forward: forward);
    _applyHoldDragAction(_holdDrag.onMove(event.pointer, event.position));
  }

  void _onPointerUp(PointerUpEvent event) {
    _activePointers.remove(event.pointer);
    if (!widget.requiresTwoFingerDrag) return;
    _filter.onPointerUp(event.pointer);
    _holdTimer?.cancel();
    _applyHoldDragAction(_holdDrag.onUp(event.pointer));
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _activePointers.remove(event.pointer);
    if (!widget.requiresTwoFingerDrag) return;
    _filter.onPointerCancel(event.pointer);
    _holdTimer?.cancel();
    _holdDrag.onCancel(event.pointer);
  }

  void _onPanZoomStart(PointerPanZoomStartEvent event) {
    _gestureStepped = false;
    _panX = 0;
    _panStepped = false;
  }

  void _onPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (_panStepped) return;
    _panX += event.panDelta.dx;
    if (_panX.abs() >= TwoFingerDragFilter.threshold) {
      _panStepped = true;
      _stepOnce(forward: _panX < 0);
    }
  }

  void _onPanZoomEnd(PointerPanZoomEndEvent event) {
    _panX = 0;
    _panStepped = false;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      // Translucent, not deferToChild: the two-finger tracker must
      // see pointers anywhere on the face, not only where the face
      // child itself hit-tests (faces have non-hittable gaps).
      behavior: HitTestBehavior.translucent,
      onPointerSignal: (event) {
        if (event is PointerScrollEvent && event.scrollDelta.dx != 0) {
          widget.faceController.step(forward: event.scrollDelta.dx > 0);
        }
      },
      onPointerPanZoomStart: _onPanZoomStart,
      onPointerPanZoomUpdate: _onPanZoomUpdate,
      onPointerPanZoomEnd: _onPanZoomEnd,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        // No double-tap and no long-press since the navigation rework: HA is
        // an app (not a double-tap destination) and the chooser is
        // gone (not a long-press destination). Single taps still
        // pass through to the face's own controls.
        // Always enabled: scrollable faces scroll vertically only,
        // so a horizontal drag is not internal input. Vertical
        // drags still go to the face's scrollable, by direction.
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() < 200) return;
          // Left-edge drags are the back gesture, not face steps:
          // from Home, back is a no-op, so step nothing.
          if (_gestureStartX >= 0 &&
              _gestureStartX < FaceNavigator.leftEdgeWidth) {
            return;
          }
          _stepOnce(forward: velocity < 0);
        },
        // Vertical drags: up opens the Apps Drawer, down returns
        // to Home. This recognizer competes with a face's own
        // vertical scrollable, so scrolling a scrollable face wins
        // over opening the drawer — internal scrolling is never
        // broken to serve navigation.
        onVerticalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity < -200) {
            widget.onSwipeUp?.call();
          } else if (velocity > 200) {
            widget.onSwipeDown?.call();
          }
        },
        child: widget.child,
      ),
    );
  }
}
