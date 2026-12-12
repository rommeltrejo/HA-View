import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_activity.dart';

void main() {
  test('throttler reports the first activity at once', () {
    var now = DateTime(2026, 10, 28, 20, 0);
    final throttler = HaActivityThrottler(now: () => now);
    expect(throttler.shouldReport(), isTrue);
  });

  test('throttler suppresses activity inside the throttle window', () {
    var now = DateTime(2026, 10, 28, 20, 0);
    final throttler = HaActivityThrottler(now: () => now);
    expect(throttler.shouldReport(), isTrue);
    now = now.add(const Duration(milliseconds: 500));
    expect(throttler.shouldReport(), isFalse);
    now = now.add(const Duration(milliseconds: 400));
    expect(throttler.shouldReport(), isFalse);
  });

  test('throttler reports again once the window passes', () {
    var now = DateTime(2026, 10, 28, 20, 0);
    final throttler = HaActivityThrottler(now: () => now);
    expect(throttler.shouldReport(), isTrue);
    now = now.add(const Duration(seconds: 1));
    expect(throttler.shouldReport(), isTrue);
  });

  test('reset makes the next activity report at once', () {
    var now = DateTime(2026, 10, 28, 20, 0);
    final throttler = HaActivityThrottler(now: () => now);
    expect(throttler.shouldReport(), isTrue);
    throttler.reset();
    expect(throttler.shouldReport(), isTrue);
  });

  test('bridge script is passive, throttled, and never intercepts', () {
    final source = HaActivityBridge.installSource;
    expect(HaActivityBridge.handlerName, 'haViewActivity');
    expect(source, contains("callHandler('haViewActivity')"));
    expect(source, contains('pointerdown'));
    expect(source, contains('wheel'));
    expect(source, contains('keydown'));
    expect(source, contains('scroll'));
    expect(source, contains('passive: true'));
    expect(source, contains('1000'));
    expect(source, isNot(contains('preventDefault')));
    expect(source, isNot(contains('stopPropagation')));
    expect(source, contains('__haViewActivityInstalled'));
  });
}
