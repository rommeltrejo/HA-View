/// Dashboard-activity reporting for idle timing.
///
/// Problem: idle timing on the HA face was app-level — time since
/// the HA face was shown — so a user actively using the dashboard
/// could still be kicked to idle faces after the idle timeout.
///
/// Mechanism, deliberately split like the long-press bridge:
///
/// - [HaActivityBridge.installSource]: thin JS installed into the
///   dashboard page. It only observes interaction (passive
///   listeners, never preventDefault, never stopPropagation) and
///   forwards a bare activity ping to Dart through a
///   flutter_inappwebview JS handler. It never decides anything,
///   and it never intercepts a dashboard tap, scroll, or control.
///   It throttles in JS (at most one ping per second) so a scroll
///   or drag cannot flood the Dart side with handler calls.
/// - [HaActivityThrottler]: the pure Dart guard. It reports an
///   activity event only if at least [throttle] has passed since
///   the last reported one, so even a misbehaving or re-installed
///   page script cannot spam idle-timer resets.
///
/// Guard: the app only acts on activity while on the HA face (see
/// main.dart's `_onDashboardActivity`). Activity never wakes the
/// app from an idle face, never switches faces, and never applies
/// while settings or the chooser are open — it only restarts the
/// idle timer that would otherwise fire while the user is busy
/// in the dashboard.
class HaActivityThrottler {
  HaActivityThrottler({
    this.throttle = const Duration(seconds: 1),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Minimum gap between reported activity events.
  final Duration throttle;
  final DateTime Function() _now;

  DateTime? _lastReported;

  /// Returns true when this activity should be reported (and
  /// records it), false when it falls inside the throttle window.
  bool shouldReport() {
    final now = _now();
    final last = _lastReported;
    if (last != null && now.difference(last) < throttle) return false;
    _lastReported = now;
    return true;
  }

  /// Forgets the last report, so the next activity reports at once.
  /// Used when the HA face is (re)shown, so a first touch after
  /// returning to the dashboard is never swallowed by a stale
  /// timestamp from the previous visit.
  void reset() => _lastReported = null;
}

/// The JS side of the bridge: handler name and install script.
/// Kept beside the throttler so the two halves cannot drift apart
/// unnoticed.
class HaActivityBridge {
  static const handlerName = 'haViewActivity';

  /// Throttle window in JS, matching [HaActivityThrottler]'s
  /// default. Kept as a literal in the script so the page side
  /// needs no Dart value passed in.
  static const throttleMs = 1000;

  static const installSource = '''
(function(){
if (window.__haViewActivityInstalled) return;
window.__haViewActivityInstalled = true;
var lastSent = 0;
function send() {
  var now = Date.now();
  if (now - lastSent < 1000) return;
  lastSent = now;
  try {
    window.flutter_inappwebview.callHandler('haViewActivity');
  } catch (err) {}
}
// pointerdown covers mouse and touch; wheel covers trackpad
// scrolling; keydown covers keyboard use; scroll (captured on
// window, since document scroll does not bubble) covers
// scrolls that arrive without a wheel event, e.g. drag scrolling.
document.addEventListener('pointerdown', send, {passive: true});
window.addEventListener('wheel', send, {passive: true});
document.addEventListener('keydown', send, {passive: true});
window.addEventListener('scroll', send, {passive: true, capture: true});
})();
''';
}
