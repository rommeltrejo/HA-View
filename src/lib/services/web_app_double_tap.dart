import 'dart:math' as math;

/// Double-tap → back for web apps (Hermes, OpenClaw).
///
/// A web app's WebView consumes its own touches, so the shell's
/// back gestures never fire over it. The bridge mirrors the HA
/// long-press bridge's split:
///
/// - [WebAppDoubleTapBridge.installSource]: thin JS installed
///   into the page. It only observes pointer events and
///   double-clicks (passive listeners, never preventDefault,
///   never stopPropagation) and forwards them to Dart. It never
///   decides anything and never intercepts a tap, scroll, or
///   control.
/// - [WebAppDoubleTapDetector]: the pure Dart state machine
///   that decides. Two quick taps (or a mouse double-click) on
///   a non-interactive area go back. Taps on controls, links,
///   inputs, or editable text are the page's own and never go
///   back — double-tapping a button must not leave the app.
class WebAppDoubleTapDetector {
  WebAppDoubleTapDetector({
    required this.onDoubleTap,
    this.tapMaxDuration = const Duration(milliseconds: 350),
    this.tapMaxMove = 24,
    this.doubleTapWindow = const Duration(milliseconds: 400),
    this.doubleTapMaxDistance = 48,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final void Function() onDoubleTap;

  /// A press longer than this is a hold, not a tap.
  final Duration tapMaxDuration;

  /// Pointer movement (CSS pixels) beyond this makes the press
  /// a scroll or drag, not a tap.
  final double tapMaxMove;

  /// The second tap must land within this gap after the first.
  final Duration doubleTapWindow;

  /// The two taps must land within this distance of each other.
  final double doubleTapMaxDistance;

  final DateTime Function() _now;

  DateTime? _downAt;
  double _downX = 0;
  double _downY = 0;
  bool _downInteractive = false;

  DateTime? _lastTapAt;
  double _lastTapX = 0;
  double _lastTapY = 0;

  DateTime? _lastFiredAt;

  void onPointerDown({
    required double x,
    required double y,
    required bool interactive,
  }) {
    _downAt = _now();
    _downX = x;
    _downY = y;
    _downInteractive = interactive;
  }

  void onPointerUp({required double x, required double y}) {
    final downAt = _downAt;
    _downAt = null;
    if (downAt == null) return;
    final now = _now();
    final held = now.difference(downAt);
    final moved = math.max((x - _downX).abs(), (y - _downY).abs());
    if (held > tapMaxDuration || moved > tapMaxMove) {
      _lastTapAt = null;
      return;
    }
    if (_downInteractive) {
      _lastTapAt = null;
      return;
    }
    final lastTapAt = _lastTapAt;
    if (lastTapAt != null &&
        now.difference(lastTapAt) <= doubleTapWindow &&
        (x - _lastTapX).abs() <= doubleTapMaxDistance &&
        (y - _lastTapY).abs() <= doubleTapMaxDistance) {
      _lastTapAt = null;
      _fire(now);
      return;
    }
    _lastTapAt = now;
    _lastTapX = x;
    _lastTapY = y;
  }

  void onPointerCancel() {
    _downAt = null;
    _lastTapAt = null;
  }

  /// A mouse double-click on a non-interactive area (the JS
  /// side already filtered interactive targets). The same
  /// double-click also arrives as two pointer taps, so firing
  /// is deduplicated: one double-tap, one back.
  void onDoubleClick() {
    _lastTapAt = null;
    _fire(_now());
  }

  void _fire(DateTime now) {
    final lastFiredAt = _lastFiredAt;
    if (lastFiredAt != null &&
        now.difference(lastFiredAt) <= const Duration(milliseconds: 600)) {
      return;
    }
    _lastFiredAt = now;
    onDoubleTap();
  }
}

/// A pointer event forwarded from the web app page.
class WebAppDoubleTapEvent {
  const WebAppDoubleTapEvent({
    required this.type,
    required this.x,
    required this.y,
    required this.interactive,
  });

  /// 'down', 'up', 'cancel', or 'dblclick'.
  final String type;
  final double x;
  final double y;
  final bool interactive;
}

/// The JS side of the bridge: handler name, install script, and
/// parsing of handler arguments. Kept beside the detector so
/// the two halves cannot drift apart unnoticed.
///
/// Interactive rule (conservative, evaluated on the event's
/// composedPath so shadow-DOM targets are seen): any native
/// control (button, link, input, select, textarea, ARIA
/// controls, editable text) counts as interactive. Anything
/// else is empty page area, where a double-tap goes back.
class WebAppDoubleTapBridge {
  static const handlerName = 'haViewWebAppDoubleTap';

  static const installSource = '''
(function(){
if (window.__haViewWebAppDoubleTapInstalled) return;
window.__haViewWebAppDoubleTapInstalled = true;
function isInteractive(el) {
  if (!el || !el.tagName) return false;
  var tag = el.tagName.toLowerCase();
  if (tag === 'button' || tag === 'a' || tag === 'input' ||
      tag === 'select' || tag === 'textarea') return true;
  if (el.closest) {
    var c = el.closest('button, a, input, select, textarea, ' +
      '[role="button"], [role="slider"], [role="switch"], ' +
      '[role="checkbox"], [role="menuitem"], [role="tab"], ' +
      '[contenteditable="true"]');
    if (c) return true;
  }
  return false;
}
function pathInteractive(e) {
  var path = e.composedPath ? e.composedPath() : [e.target];
  for (var i = 0; i < path.length; i++) {
    if (isInteractive(path[i])) return true;
  }
  return false;
}
function send(type, e) {
  try {
    var interactive = type === 'down' ? pathInteractive(e) : false;
    window.flutter_inappwebview.callHandler(
      '$handlerName', type, e.clientX || 0, e.clientY || 0, interactive);
  } catch (err) {}
}
var pid = null;
document.addEventListener('pointerdown', function(e) {
  if (pid !== null) return;
  pid = e.pointerId;
  send('down', e);
}, {passive: true});
document.addEventListener('pointerup', function(e) {
  if (e.pointerId !== pid) return;
  pid = null;
  send('up', e);
}, {passive: true});
document.addEventListener('pointercancel', function(e) {
  if (e.pointerId !== pid) return;
  pid = null;
  send('cancel', e);
}, {passive: true});
document.addEventListener('dblclick', function(e) {
  if (pathInteractive(e)) return;
  try {
    window.flutter_inappwebview.callHandler(
      '$handlerName', 'dblclick', e.clientX || 0, e.clientY || 0, false);
  } catch (err) {}
}, {passive: true});
})();
''';

  /// Parses one JS handler call. Bad input yields null, never a
  /// throw — a malformed page message must not crash the app.
  static WebAppDoubleTapEvent? parseMessage(List<dynamic> args) {
    if (args.isEmpty) return null;
    final type = args[0];
    if (type is! String ||
        (type != 'down' &&
            type != 'up' &&
            type != 'cancel' &&
            type != 'dblclick')) {
      return null;
    }
    double asDouble(dynamic value) =>
        value is num ? value.toDouble() : 0;
    final interactive = args.length > 3 && args[3] == true;
    return WebAppDoubleTapEvent(
      type: type,
      x: args.length > 1 ? asDouble(args[1]) : 0,
      y: args.length > 2 ? asDouble(args[2]) : 0,
      interactive: interactive,
    );
  }

  /// Feeds one parsed event into [detector].
  static void handle(
    WebAppDoubleTapDetector detector,
    List<dynamic> args,
  ) {
    final event = parseMessage(args);
    if (event == null) return;
    switch (event.type) {
      case 'down':
        detector.onPointerDown(
          x: event.x,
          y: event.y,
          interactive: event.interactive,
        );
      case 'up':
        detector.onPointerUp(x: event.x, y: event.y);
      case 'cancel':
        detector.onPointerCancel();
      case 'dblclick':
        detector.onDoubleClick();
    }
  }
}
