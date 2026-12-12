import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/face_drag_filter.dart';
import 'package:ha_view/services/ha_swipe.dart';

void main() {
  test('single finger never steps, however far it moves', () {
    final filter = TwoFingerDragFilter();
    expect(HaSwipeBridge.handle(filter, ['down', 1, 200.0]), isNull);
    expect(HaSwipeBridge.handle(filter, ['move', 1, 50.0]), isNull);
    expect(HaSwipeBridge.handle(filter, ['up', 1, 50.0]), isNull);
  });

  test('two-finger drag left steps forward, once per gesture', () {
    final filter = TwoFingerDragFilter();
    HaSwipeBridge.handle(filter, ['down', 1, 200.0]);
    HaSwipeBridge.handle(filter, ['down', 2, 300.0]);
    expect(HaSwipeBridge.handle(filter, ['move', 1, 180.0]), isNull);
    expect(HaSwipeBridge.handle(filter, ['move', 2, 240.0]), isNull);
    expect(HaSwipeBridge.handle(filter, ['move', 2, 200.0]), isTrue);
    expect(HaSwipeBridge.handle(filter, ['move', 2, 100.0]), isNull);
    HaSwipeBridge.handle(filter, ['up', 1, 180.0]);
    HaSwipeBridge.handle(filter, ['up', 2, 100.0]);
  });

  test('two-finger drag right steps back', () {
    final filter = TwoFingerDragFilter();
    HaSwipeBridge.handle(filter, ['down', 1, 200.0]);
    HaSwipeBridge.handle(filter, ['down', 2, 300.0]);
    HaSwipeBridge.handle(filter, ['move', 1, 260.0]);
    expect(HaSwipeBridge.handle(filter, ['move', 2, 360.0]), isFalse);
  });

  test('malformed messages are ignored, never throw', () {
    final filter = TwoFingerDragFilter();
    expect(HaSwipeBridge.handle(filter, []), isNull);
    expect(HaSwipeBridge.handle(filter, ['bogus', 1, 100.0]), isNull);
    expect(HaSwipeBridge.handle(filter, ['down', 'x', 'y']), isNull);
    expect(HaSwipeBridge.parseMessage(['down']), isNotNull);
  });

  test('wheel direction maps to a step, unknown maps to null', () {
    final bridge = HaWheelSwipeBridge();
    expect(bridge.handleDirection('forward'), isTrue);
    expect(bridge.handleDirection('back'), isFalse);
    expect(bridge.handleDirection('bogus'), isNull);
    expect(bridge.handleDirection(''), isNull);
  });

  test('wheel install source only steps on horizontal wheel', () {
    // JS-side accumulation is in the install source; check the
    // guards that keep vertical dashboard scrolling untouched.
    expect(HaWheelSwipeBridge.installSource, contains('deltaX'));
    expect(HaWheelSwipeBridge.installSource, contains('deltaY'));
    expect(HaWheelSwipeBridge.installSource, contains('dblclick'));
  });

  test('swipe install source uses touch events, not pointer events', () {
    // Pointer events are cancelled by Android's pinch handling;
    // touch events keep arriving for both fingers.
    expect(HaSwipeBridge.installSource, contains('touchstart'));
    expect(HaSwipeBridge.installSource, contains('touchmove'));
    expect(HaSwipeBridge.installSource, contains('touchcancel'));
    expect(HaSwipeBridge.installSource, isNot(contains('pointerdown')));
    expect(HaSwipeBridge.installSource, isNot(contains('pointermove')));
  });
}
