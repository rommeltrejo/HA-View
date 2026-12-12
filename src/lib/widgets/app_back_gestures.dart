import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Back gestures for app screens (apps, Settings, the Apps
/// Drawer):
///
/// - Swipe down (a downward drag that ends with velocity) goes
///   back.
/// - Swipe from the left edge to the right goes back.
///
/// Both call [onBack]; the caller owns the destination (from
/// an app, back returns to where the app was opened from —
/// after any internal back step the app registers with
/// [AppBackController]; from the drawer itself, back means
/// Home). From Home itself these gestures are not installed,
/// so on Home they are a no-op by construction.
///
/// The left edge is the first [edgeWidth] logical pixels. A
/// rightward drag that starts anywhere else is not a back gesture:
/// on Settings that drag stays internal, and on Home (where this
/// widget is not used) a rightward drag switches faces.
///
/// Either speed or distance counts as a swipe: a drag that ends
/// with at least [swipeVelocity], or one that travels at least
/// [swipeDistance] in the back direction, goes back. A mouse user
/// on a laptop drags slowly and deliberately, so a velocity-only
/// rule left them stuck; distance makes the same gesture work at
/// any speed. A short, slow nudge (under [swipeDistance] and under
/// [swipeVelocity]) still does nothing.
///
/// The swipe is a custom recognizer, not GestureDetector's drag
/// callbacks: the framework's drag slop for a mouse is 1px, so a
/// trackpad click whose press jitters a pixel or two let the
/// swipe claim the gesture and the button underneath never got
/// the tap — the firing alarm's Snooze and Dismiss went dead
/// (2026-11-11). The custom recognizer waits [swipeDeadZone]
/// (18px, the same leeway a finger tap gets) in the back
/// direction before it claims, for every pointer kind, so clicks
/// always land. It still competes in the gesture arena with
/// inner scrollables, so a touch or trackpad scroll inside
/// Settings wins over a swipe-down (the scrollable is the deeper
/// recognizer, with the same 18px slop). A mouse drag does not
/// scroll lists at all — mouse is not a scroll drag device, the
/// wheel does that — so a mouse drag down is simply a back
/// swipe. Swipe-down therefore works reliably over
/// non-scrollable parts of an app screen and is best-effort
/// over scrollable content; the left-edge swipe is the reliable
/// back path from a scrollable app screen.
class AppBackGestures extends StatelessWidget {
  const AppBackGestures({super.key, required this.onBack, required this.child});

  final void Function() onBack;
  final Widget child;

  /// Width of the left-edge zone, in logical pixels.
  static const double edgeWidth = 48.0;

  /// Minimum drag-end velocity that counts as a swipe.
  static const double swipeVelocity = 200.0;

  /// Minimum drag distance that counts as a swipe, whatever the
  /// speed. A slow drag that travels this far in the back
  /// direction goes back; a shorter one does not.
  static const double swipeDistance = 100.0;

  /// Movement in the back direction before the swipe claims the
  /// gesture, for every pointer kind. A click's press jitter
  /// stays under this, so button taps always land; a real swipe
  /// clears it at once.
  static const double swipeDeadZone = 18.0;

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: <Type, GestureRecognizerFactory>{
        _SwipeDownRecognizer:
            GestureRecognizerFactoryWithHandlers<_SwipeDownRecognizer>(
              _SwipeDownRecognizer.new,
              (_SwipeDownRecognizer instance) {
                instance.onBack = onBack;
              },
            ),
        _EdgeSwipeRecognizer:
            GestureRecognizerFactoryWithHandlers<_EdgeSwipeRecognizer>(
              _EdgeSwipeRecognizer.new,
              (_EdgeSwipeRecognizer instance) {
                instance.onBack = onBack;
              },
            ),
      },
      child: child,
    );
  }
}

/// Lets the open app claim a back press for an internal
/// step before the shell leaves the app — Reminders drilled
/// into a list goes back to its lists overview first, an
/// enlarged camera collapses to the grid first, Weather's
/// locations menu closes first. The shell owns one
/// controller, hands it to the apps that have an internal
/// back step, and asks it first on every app back (chevron
/// or swipe): a registered handler runs and the back is
/// consumed; with no handler, back leaves the app for the
/// Apps Drawer. Apps set the handler from their current
/// state on every build and clear it on dispose, so it can
/// never outlive the state it describes.
class AppBackController {
  VoidCallback? _handler;

  /// Register (or clear, with null) the app's internal
  /// back step for its current state.
  void setHandler(VoidCallback? handler) => _handler = handler;

  /// Forget any registered step (screen changes).
  void clear() => _handler = null;

  /// Run the registered internal back step, if any.
  /// Returns true when the back was consumed inside the
  /// app and the shell must not leave it.
  bool handleBack() {
    final handler = _handler;
    if (handler == null) return false;
    handler();
    return true;
  }
}

/// Where back returns to, most recent last. Every navigation
/// records the screen it leaves, so back remembers whether
/// an app was opened from a face or from the Apps Drawer
/// menu — and, for an app opened from another app (Home's
/// camera tile opens Cameras), returns to that app first.
/// The shell names destinations as strings ('home', 'drawer',
/// 'ha', 'settings', 'app:ID').
class BackReturnStack {
  final List<String> _stack = [];

  /// Record [leaving] as back's return target. Navigating to
  /// the screen already showing records nothing.
  void recordLeaving(String leaving, {required String entering}) {
    if (leaving == entering) return;
    _stack.add(leaving);
  }

  /// The destination back returns to, or null when nothing
  /// is remembered (the shell then falls back to the menu,
  /// or to setup/Home before any address is saved).
  String? pop() => _stack.isEmpty ? null : _stack.removeLast();

  /// Forget every return target (going Home).
  void clear() => _stack.clear();

  bool get isEmpty => _stack.isEmpty;
  int get length => _stack.length;
}

/// One back-swipe direction, as a gesture-arena competitor: it
/// tracks the pointer, claims the gesture once the pointer has
/// moved [AppBackGestures.swipeDeadZone] in the back direction,
/// and on release calls [onBack] when the drag ends fast or far
/// enough. Until it claims, taps and scrolls underneath win
/// their own arenas untouched.
abstract class _BackSwipeRecognizer extends OneSequenceGestureRecognizer {
  VoidCallback? onBack;

  Offset? _down;
  Offset _last = Offset.zero;
  VelocityTracker? _tracker;
  int? _pointer;
  bool _accepted = false;

  /// Whether a pointer-down at [event] may start this swipe.
  /// The edge swipe only starts inside the left-edge zone.
  bool _isBackStart(PointerDownEvent event);

  /// Displacement in the back direction from [from] to [to].
  /// Positive means towards back; anything else never claims.
  double _backDistance(Offset from, Offset to);

  /// The velocity estimate's component in the back direction.
  double _backVelocity(VelocityEstimate estimate);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null) return;
    if (!_isBackStart(event)) return;
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _down = event.position;
    _last = event.position;
    _tracker = VelocityTracker.withKind(event.kind);
    _tracker!.addPosition(event.timeStamp, event.localPosition);
    _accepted = false;
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer || _down == null) return;
    if (event is PointerMoveEvent) {
      _tracker?.addPosition(event.timeStamp, event.localPosition);
      _last = event.position;
      if (!_accepted &&
          _backDistance(_down!, _last) >
              AppBackGestures.swipeDeadZone) {
        resolve(GestureDisposition.accepted);
      }
    } else if (event is PointerUpEvent) {
      if (_accepted) {
        final estimate = _tracker?.getVelocityEstimate();
        final velocity =
            estimate == null ? 0.0 : _backVelocity(estimate);
        final distance = _backDistance(_down!, _last);
        if (velocity >= AppBackGestures.swipeVelocity ||
            distance >= AppBackGestures.swipeDistance) {
          onBack?.call();
        }
      }
      stopTrackingPointer(event.pointer);
    } else if (event is PointerCancelEvent) {
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void acceptGesture(int pointer) {
    _accepted = true;
  }

  @override
  void rejectGesture(int pointer) {
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    if (!_accepted) resolve(GestureDisposition.rejected);
    _pointer = null;
    _down = null;
    _tracker = null;
    _accepted = false;
  }
}

/// Swipe down, starting anywhere, goes back.
class _SwipeDownRecognizer extends _BackSwipeRecognizer {
  @override
  String get debugDescription => 'swipe down to go back';

  @override
  bool _isBackStart(PointerDownEvent event) => true;

  @override
  double _backDistance(Offset from, Offset to) => to.dy - from.dy;

  @override
  double _backVelocity(VelocityEstimate estimate) =>
      estimate.pixelsPerSecond.dy;
}

/// Swipe right, starting inside the left-edge zone, goes
/// back. A rightward drag that starts anywhere else is not
/// a back gesture, so the recognizer ignores it entirely.
class _EdgeSwipeRecognizer extends _BackSwipeRecognizer {
  @override
  String get debugDescription => 'left-edge swipe to go back';

  @override
  bool _isBackStart(PointerDownEvent event) =>
      event.position.dx < AppBackGestures.edgeWidth;

  @override
  double _backDistance(Offset from, Offset to) => to.dx - from.dx;

  @override
  double _backVelocity(VelocityEstimate estimate) =>
      estimate.pixelsPerSecond.dx;
}

/// A back chevron for app headers: the visible way out of an app,
/// alongside the [AppBackGestures] swipes. Apps pass their
/// [onBack] (usually the shell's back-to-the-Apps-Drawer,
/// after any internal back step); a view with no back
/// action omits the button rather than showing a dead one.
///
/// Plain form: a chevron in the palette text colour, for headers
/// on a palette ground. Scrim form ([scrim]): a white chevron on
/// a dark translucent circle, for floating over imagery — sky,
/// photo, blurred art — in the same style as Weather's menu
/// button. Tooltip is 'Back' in both forms.
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    required this.onBack,
    this.scrim = false,
    this.color,
  });

  final VoidCallback onBack;

  /// True when the button floats over imagery.
  final bool scrim;

  /// Icon colour for the plain form. Null follows the icon theme.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (!scrim) {
      return IconButton(
        icon: const Icon(Icons.chevron_left, size: 28),
        tooltip: 'Back',
        color: color,
        onPressed: onBack,
      );
    }
    return Tooltip(
      message: 'Back',
      child: GestureDetector(
        onTap: onBack,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.chevron_left, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}
