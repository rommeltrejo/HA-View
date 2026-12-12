import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/web_app_double_tap.dart';

/// Double-tap on an empty area goes back from a web app;
/// taps on the page's own controls never do.
void main() {
  group('WebAppDoubleTapDetector', () {
    late DateTime now;
    late int fires;
    late WebAppDoubleTapDetector detector;

    setUp(() {
      now = DateTime(2026, 12, 6, 12);
      fires = 0;
      detector = WebAppDoubleTapDetector(
        onDoubleTap: () => fires++,
        now: () => now,
      );
    });

    void tap({
      double x = 100,
      double y = 100,
      bool interactive = false,
      Duration hold = const Duration(milliseconds: 80),
    }) {
      detector.onPointerDown(x: x, y: y, interactive: interactive);
      now = now.add(hold);
      detector.onPointerUp(x: x, y: y);
    }

    test('two quick taps on empty area fire once', () {
      tap();
      now = now.add(const Duration(milliseconds: 150));
      tap();
      expect(fires, 1);
    });

    test('a single tap does not fire', () {
      tap();
      expect(fires, 0);
    });

    test('taps too far apart in time do not fire', () {
      tap();
      now = now.add(const Duration(milliseconds: 600));
      tap();
      expect(fires, 0);
    });

    test('taps too far apart in space do not fire', () {
      tap(x: 100, y: 100);
      now = now.add(const Duration(milliseconds: 150));
      tap(x: 300, y: 100);
      expect(fires, 0);
    });

    test('a tap on a control breaks the pair', () {
      tap();
      now = now.add(const Duration(milliseconds: 150));
      tap(interactive: true);
      expect(fires, 0);
      // The control tap does not pair with the next empty tap.
      now = now.add(const Duration(milliseconds: 150));
      tap();
      expect(fires, 0);
    });

    test('two taps on controls never fire', () {
      tap(interactive: true);
      now = now.add(const Duration(milliseconds: 150));
      tap(interactive: true);
      expect(fires, 0);
    });

    test('a long hold is not a tap', () {
      tap(hold: const Duration(milliseconds: 600));
      now = now.add(const Duration(milliseconds: 150));
      tap();
      expect(fires, 0);
    });

    test('a drag is not a tap', () {
      detector.onPointerDown(x: 100, y: 100, interactive: false);
      now = now.add(const Duration(milliseconds: 80));
      detector.onPointerUp(x: 200, y: 100);
      now = now.add(const Duration(milliseconds: 150));
      tap();
      expect(fires, 0);
    });

    test('double-click fires, and the tap pair does not double-fire', () {
      tap();
      now = now.add(const Duration(milliseconds: 150));
      tap();
      detector.onDoubleClick();
      expect(fires, 1);
    });

    test('double-click alone fires', () {
      detector.onDoubleClick();
      expect(fires, 1);
    });

    test('a second double-tap after the dedupe window fires again', () {
      tap();
      now = now.add(const Duration(milliseconds: 150));
      tap();
      expect(fires, 1);
      now = now.add(const Duration(seconds: 2));
      tap();
      now = now.add(const Duration(milliseconds: 150));
      tap();
      expect(fires, 2);
    });
  });

  group('WebAppDoubleTapBridge.parseMessage', () {
    test('parses a down event', () {
      final event = WebAppDoubleTapBridge.parseMessage(
        ['down', 10, 20, true],
      );
      expect(event, isNotNull);
      expect(event!.type, 'down');
      expect(event.x, 10);
      expect(event.y, 20);
      expect(event.interactive, isTrue);
    });

    test('rejects bad input without throwing', () {
      expect(WebAppDoubleTapBridge.parseMessage([]), isNull);
      expect(WebAppDoubleTapBridge.parseMessage(['nope']), isNull);
      expect(WebAppDoubleTapBridge.parseMessage([42]), isNull);
    });
  });
}
