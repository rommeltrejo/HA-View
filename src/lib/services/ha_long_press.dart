import 'dart:async';

/// Long-press → chooser from the HA face.
///
/// The HA face is a WebView that consumes its own touches, so the
/// FaceNavigator long-press never fires there. The bridge is split
/// in two, deliberately:
///
/// - [HaLongPressBridge.installSource]: thin JS installed into the
///   dashboard page. It only observes pointer events (passive
///   listeners, never preventDefault, never stopPropagation) and
///   forwards them to Dart through a flutter_inappwebview JS
///   handler. It never decides anything, and it never intercepts
///   a dashboard tap, scroll, or control.
/// - [HaLongPressDetector]: the pure Dart state machine that
///   decides. It mirrors Flutter's long-press: ~500 ms held, no
///   significant movement. It fires only for presses the page
///   reported as non-interactive (see the bridge's interactive
///   rule), so a long-press on a dashboard card or control is
///   left entirely to the dashboard — its own hold behaviour
///   (e.g. more-info) is preserved. The chooser therefore opens
///   from a long-press on the dashboard background (gaps between
///   cards, header, view background), not from anywhere on the
///   page. That restriction is the price of not breaking the
///   dashboard, and it is documented, not hidden.
class HaLongPressDetector {
  HaLongPressDetector({
    required this.onLongPress,
    this.longPressDuration = const Duration(milliseconds: 500),
    this.moveThreshold = 10,
  });

  final void Function() onLongPress;

  /// Flutter's long-press timeout.
  final Duration longPressDuration;

  /// Pointer movement, in CSS pixels, that cancels a press (a
  /// scroll, not a hold).
  final double moveThreshold;

  Timer? _timer;
  double? _downX;
  double? _downY;
  bool _interactive = false;
  bool _fired = false;

  bool get _armed => _timer != null;

  void onPointerDown({
    required double x,
    required double y,
    required bool interactive,
  }) {
    if (_armed) return;
    _downX = x;
    _downY = y;
    _interactive = interactive;
    _fired = false;
    if (interactive) return;
    _timer = Timer(longPressDuration, () {
      _timer = null;
      if (!_fired && !_interactive) {
        _fired = true;
        onLongPress();
      }
    });
  }

  void onPointerMove({required double x, required double y}) {
    final downX = _downX;
    final downY = _downY;
    if (!_armed || downX == null || downY == null) return;
    if ((x - downX).abs() > moveThreshold ||
        (y - downY).abs() > moveThreshold) {
      _cancel();
    }
  }

  void onPointerUp() => _cancel();

  void onPointerCancel() => _cancel();

  void _cancel() {
    _timer?.cancel();
    _timer = null;
    _downX = null;
    _downY = null;
    _interactive = false;
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}

/// A pointer event forwarded from the dashboard page.
class HaLongPressEvent {
  const HaLongPressEvent({
    required this.type,
    required this.x,
    required this.y,
    required this.interactive,
  });

  final String type;
  final double x;
  final double y;
  final bool interactive;
}

/// The JS side of the bridge: handler name, install script, and
/// parsing of handler arguments. Kept beside the detector so the
/// two halves cannot drift apart unnoticed.
///
/// Interactive rule (conservative, evaluated on the event's
/// composedPath so shadow-DOM targets are seen, not just the
/// retargeted host): any native control (button, link, input,
/// select, textarea, ARIA controls, editable text), any Lovelace
/// card (hui-* tags, ha-card), and any dialog counts as
/// interactive. Anything else — the page, panel, and view
/// containers — is dashboard background.
class HaLongPressBridge {
  static const handlerName = 'haViewLongPress';

  static const installSource = '''
(function(){
if (window.__haViewLongPressInstalled) return;
window.__haViewLongPressInstalled = true;
function isInteractive(el) {
  if (!el || !el.tagName) return false;
  var tag = el.tagName.toLowerCase();
  if (tag === 'button' || tag === 'a' || tag === 'input' ||
      tag === 'select' || tag === 'textarea') return true;
  if (tag.indexOf('hui-') === 0) return true;
  if (tag === 'ha-card' || tag === 'ha-dialog' ||
      tag === 'more-info-dialog' || tag === 'mwc-button' ||
      tag === 'mwc-icon-button' || tag === 'ha-icon-button' ||
      tag === 'ha-switch' || tag === 'ha-slider' ||
      tag === 'mwc-switch' || tag === 'paper-slider') return true;
  if (el.closest) {
    var c = el.closest('button, a, input, select, textarea, ' +
      '[role="button"], [role="slider"], [role="switch"], ' +
      '[role="checkbox"], [role="menuitem"], ' +
      '[contenteditable="true"], ha-card, ha-dialog');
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
document.addEventListener('pointermove', function(e) {
  if (e.pointerId !== pid) return;
  send('move', e);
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
})();
''';

  /// Parses one JS handler call. Bad input yields null, never a
  /// throw — a malformed page message must not crash the face.
  static HaLongPressEvent? parseMessage(List<dynamic> args) {
    if (args.isEmpty) return null;
    final type = args[0];
    if (type is! String ||
        (type != 'down' &&
            type != 'move' &&
            type != 'up' &&
            type != 'cancel')) {
      return null;
    }
    double asDouble(dynamic value) =>
        value is num ? value.toDouble() : 0;
    final interactive = args.length > 3 && args[3] == true;
    return HaLongPressEvent(
      type: type,
      x: args.length > 1 ? asDouble(args[1]) : 0,
      y: args.length > 2 ? asDouble(args[2]) : 0,
      interactive: interactive,
    );
  }

  /// Routes a parsed event into a detector.
  static void handle(HaLongPressDetector detector, List<dynamic> args) {
    final event = parseMessage(args);
    if (event == null) return;
    switch (event.type) {
      case 'down':
        detector.onPointerDown(
          x: event.x,
          y: event.y,
          interactive: event.interactive,
        );
      case 'move':
        detector.onPointerMove(x: event.x, y: event.y);
      case 'up':
        detector.onPointerUp();
      case 'cancel':
        detector.onPointerCancel();
    }
  }
}
