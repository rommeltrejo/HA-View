import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_long_press.dart';

void main() {
  HaLongPressDetector detectorWith(
    void Function() onLongPress, {
    Duration duration = const Duration(milliseconds: 20),
  }) {
    return HaLongPressDetector(
      onLongPress: onLongPress,
      longPressDuration: duration,
    );
  }

  test('fires after the hold on a non-interactive press', () async {
    var fired = 0;
    final detector = detectorWith(() => fired++);
    detector.onPointerDown(x: 10, y: 10, interactive: false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(fired, 1);
    detector.dispose();
  });

  test('does not fire on an interactive press', () async {
    var fired = 0;
    final detector = detectorWith(() => fired++);
    detector.onPointerDown(x: 10, y: 10, interactive: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(fired, 0);
    detector.dispose();
  });

  test('does not fire on an early release', () async {
    var fired = 0;
    final detector = detectorWith(() => fired++);
    detector.onPointerDown(x: 10, y: 10, interactive: false);
    detector.onPointerUp();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(fired, 0);
    detector.dispose();
  });

  test('movement beyond the threshold cancels the press', () async {
    var fired = 0;
    final detector = detectorWith(() => fired++);
    detector.onPointerDown(x: 10, y: 10, interactive: false);
    detector.onPointerMove(x: 30, y: 10);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(fired, 0);
    detector.dispose();
  });

  test('small movement does not cancel the press', () async {
    var fired = 0;
    final detector = detectorWith(() => fired++);
    detector.onPointerDown(x: 10, y: 10, interactive: false);
    detector.onPointerMove(x: 12, y: 12);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(fired, 1);
    detector.dispose();
  });

  test('fires once per press, and a second press works', () async {
    var fired = 0;
    final detector = detectorWith(() => fired++);
    detector.onPointerDown(x: 10, y: 10, interactive: false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    detector.onPointerUp();
    detector.onPointerDown(x: 10, y: 10, interactive: false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(fired, 2);
    detector.dispose();
  });

  test('bridge parses handler args and rejects bad input', () {
    final event = HaLongPressBridge.parseMessage(['down', 10, 20, false])!;
    expect(event.type, 'down');
    expect(event.x, 10);
    expect(event.interactive, isFalse);
    expect(HaLongPressBridge.parseMessage([]), isNull);
    expect(HaLongPressBridge.parseMessage(['tap', 0, 0, false]), isNull);
    expect(HaLongPressBridge.parseMessage(['down']), isNotNull);
  });

  test('bridge install script is guarded, passive, and conservative', () {
    final source = HaLongPressBridge.installSource;
    expect(source, contains(HaLongPressBridge.handlerName));
    expect(source, contains('__haViewLongPressInstalled'));
    expect(source, contains('{passive: true}'));
    expect(source, contains('composedPath'));
    expect(source, contains('ha-card'));
    expect(source, contains("indexOf('hui-')"));
    expect(source.contains('preventDefault'), isFalse);
    expect(source.contains('stopPropagation'), isFalse);
  });
}
