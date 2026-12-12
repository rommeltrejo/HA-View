import 'face_drag_filter.dart';

/// Two-finger swipe → face step from the HA face.
///
/// The HA face is a WebView that consumes its own touches, so the
/// FaceNavigator two-finger tracker never fires there — that is why
/// swiping on the dashboard did nothing. Like the long-press bridge,
/// this one is split in two, deliberately:
///
/// - [HaSwipeBridge.installSource]: thin JS installed into the
///   dashboard page. It only observes touch events (passive
///   listeners, never preventDefault, never stopPropagation) and
///   forwards touch down/move/up/cancel events to Dart through a
///   flutter_inappwebview JS handler. It never decides anything,
///   and it never intercepts a dashboard tap, scroll, or control.
///   Single-finger movement is never forwarded as a step: the
///   Dart filter only counts movement made while two or more
///   touches are down.
///   Touch, not pointer, events: the original pointer bridge
///   worked on desktop touchscreens but never stepped on Android
///   — Android's WebView treats a two-finger touch as a pinch
///   gesture and cancels the pointer events, so the Dart filter
///   never reached its threshold. Touch events are the native
///   pipeline and keep arriving for both fingers. Do not feed
///   both pointer and touch events into the same filter: a single
///   finger would then count as two pointers (one pointer id,
///   one touch id, same x) and single-finger dashboard scrolling
///   would step faces.
/// - The Dart side feeds those events into [TwoFingerDragFilter]
///   — the same filter idle faces use — so the threshold (48 px
///   average horizontal movement, once per gesture) and the
///   direction (drag left = next face, drag right = previous
///   face) match the rest of the app exactly.
///
/// A step from the HA face lands on the first rotation face for
/// a left swipe and the last rotation face for a right swipe,
/// because the HA face itself is not a rotation face (see
/// FaceController.step). A pinned face stops stepping, as usual.
///
/// Desktop trackpad/mouse wheel: the touch bridge above is
/// touch-only, so a trackpad swipe on a desktop dashboard never
/// reached it — the WebView swallows the gesture and the user was
/// stuck on the HA face until the idle timer fired. The dashboard
/// scrolls vertically and never uses horizontal wheel, so
/// [HaWheelSwipeBridge] turns a horizontal wheel gesture
/// (trackpad two-finger swipe, tilt wheel) into a step, using the
/// same forward/back convention as idle faces: positive deltaX
/// steps forward, negative steps back. Vertical wheel is ignored,
/// so normal dashboard scrolling is untouched.
class HaSwipeBridge {
  static const handlerName = 'haViewSwipe';

  static const installSource =
      '''
(function(){
if (window.__haViewSwipeInstalled) return;
window.__haViewSwipeInstalled = true;
function send(type, touch) {
  try {
    window.flutter_inappwebview.callHandler(
      '$handlerName', type, touch.identifier || 0, touch.clientX || 0);
  } catch (err) {}
}
document.addEventListener('touchstart', function(e) {
  for (var i = 0; i < e.changedTouches.length; i++) {
    send('down', e.changedTouches[i]);
  }
}, {passive: true});
document.addEventListener('touchmove', function(e) {
  for (var i = 0; i < e.changedTouches.length; i++) {
    send('move', e.changedTouches[i]);
  }
}, {passive: true});
function end(e) {
  for (var i = 0; i < e.changedTouches.length; i++) {
    send('up', e.changedTouches[i]);
  }
}
document.addEventListener('touchend', end, {passive: true});
document.addEventListener('touchcancel', end, {passive: true});
})();
''';

  /// Parses one JS handler call. Bad input yields null, never a
  /// throw — a malformed page message must not crash the face.
  static HaSwipeEvent? parseMessage(List<dynamic> args) {
    if (args.isEmpty) return null;
    final type = args[0];
    if (type is! String || (type != 'down' && type != 'move' && type != 'up')) {
      return null;
    }
    int asInt(dynamic value) => value is num ? value.toInt() : 0;
    double asDouble(dynamic value) => value is num ? value.toDouble() : 0;
    return HaSwipeEvent(
      type: type,
      pointerId: args.length > 1 ? asInt(args[1]) : 0,
      x: args.length > 2 ? asDouble(args[2]) : 0,
    );
  }

  /// Routes a parsed event into the shared two-finger filter.
  /// Returns true for a forward step (drag left), false for a
  /// back step (drag right), or null when no step fires.
  static bool? handle(TwoFingerDragFilter filter, List<dynamic> args) {
    final event = parseMessage(args);
    if (event == null) return null;
    switch (event.type) {
      case 'down':
        filter.onPointerDown(event.pointerId, event.x);
      case 'move':
        return filter.onPointerMove(event.pointerId, event.x);
      case 'up':
        filter.onPointerUp(event.pointerId);
    }
    return null;
  }
}

/// A pointer event forwarded from the dashboard page.
class HaSwipeEvent {
  const HaSwipeEvent({
    required this.type,
    required this.pointerId,
    required this.x,
  });

  final String type;
  final int pointerId;
  final double x;
}

/// Horizontal wheel → face step, for the HA face on desktop.
/// Pure logic, unit-testable: accumulate horizontal wheel delta,
/// step once when it passes [threshold], then reset. Vertical
/// wheel (dashboard scrolling) never steps.
class HaWheelSwipeBridge {
  static const handlerName = 'haViewWheelSwipe';

  /// Cumulative horizontal wheel delta that counts as a swipe.
  static const double threshold = 100.0;

  static const installSource =
      '''
(function(){
if (window.__haViewWheelSwipeInstalled) return;
window.__haViewWheelSwipeInstalled = true;
var wheelX = 0;
var wheelTimer = null;
document.addEventListener('wheel', function(e) {
  // Horizontal wheel only; vertical wheel scrolls the dashboard.
  if (Math.abs(e.deltaX) <= Math.abs(e.deltaY)) {
    wheelX = 0;
    return;
  }
  wheelX += e.deltaX;
  if (wheelTimer) clearTimeout(wheelTimer);
  wheelTimer = setTimeout(function() { wheelX = 0; }, 300);
  if (Math.abs(wheelX) >= $threshold) {
    var dir = wheelX > 0 ? 'forward' : 'back';
    wheelX = 0;
    try {
      window.flutter_inappwebview.callHandler('$handlerName', dir);
    } catch (err) {}
  }
}, {passive: true});
// Double-click on a non-interactive dashboard area opens the
// chooser, so a mouse-only user is never stuck on the HA face.
// Double-click on a card/button does nothing here: the dashboard
// already handled that click, and opening the chooser on top of
// it would be a surprise.
function dblInteractive(el) {
  if (!el || !el.tagName) return false;
  if (el.closest) {
    return !!el.closest('button, a, input, select, textarea, ' +
      '[role="button"], [role="slider"], [role="switch"], ' +
      '[role="checkbox"], [role="menuitem"], ha-card, ha-dialog');
  }
  return false;
}
document.addEventListener('dblclick', function(e) {
  var path = e.composedPath ? e.composedPath() : [e.target];
  for (var i = 0; i < path.length; i++) {
    if (dblInteractive(path[i])) return;
  }
  try {
    window.flutter_inappwebview.callHandler('haViewHaDoubleClick');
  } catch (err) {}
}, {passive: true});
})();
''';

  /// Maps a JS wheel direction to a step. Returns true for a
  /// forward step, false for a back step, or null for anything
  /// else. The JS side accumulates deltaX and only calls the
  /// handler on a step, so in production this receives a single
  /// direction per swipe.
  bool? handleDirection(String direction) {
    if (direction == 'forward') return true;
    if (direction == 'back') return false;
    return null;
  }
}
