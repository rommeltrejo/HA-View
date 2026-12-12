import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/timer_face.dart';

void main() {
  test('rect ring starts at 12 oclock, then right, bottom, left', () {
    const w = 800.0;
    const h = 600.0;
    final top = rectRingPointAt(0, w, h);
    expect(top.point.dx, closeTo(w / 2, 1));
    expect(top.point.dy, lessThan(100));
    final right = rectRingPointAt(0.25, w, h);
    expect(right.point.dx, greaterThan(w - 100));
    expect(right.point.dy, closeTo(h / 2, 60));
    final bottom = rectRingPointAt(0.5, w, h);
    expect(bottom.point.dx, closeTo(w / 2, 1));
    expect(bottom.point.dy, greaterThan(h - 100));
  });
}
