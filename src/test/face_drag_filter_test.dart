import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/face_drag_filter.dart';
import 'package:ha_view/widgets/face_navigator.dart';
import 'fake_face_settings.dart';

void main() {
  group('TwoFingerDragFilter', () {
    test('a single pointer can never step, however far it moves', () {
      final filter = TwoFingerDragFilter();
      filter.onPointerDown(1, 400);
      expect(filter.onPointerMove(1, 100), isNull);
      expect(filter.onPointerMove(1, 700), isNull);
    });

    test('two pointers below the threshold do not step', () {
      final filter = TwoFingerDragFilter();
      filter.onPointerDown(1, 400);
      filter.onPointerDown(2, 500);
      expect(filter.onPointerMove(1, 390), isNull);
      expect(filter.onPointerMove(2, 490), isNull);
    });

    test('two pointers past the threshold step, left is forward', () {
      final filter = TwoFingerDragFilter();
      filter.onPointerDown(1, 400);
      filter.onPointerDown(2, 500);
      // One finger alone moves 60px: average is only 30px, no step.
      expect(filter.onPointerMove(1, 340), isNull);
      // Both fingers move 60px: average 60px, steps forward.
      expect(filter.onPointerMove(2, 440), true);
    });

    test('two pointers past the threshold right step back', () {
      final filter = TwoFingerDragFilter();
      filter.onPointerDown(1, 400);
      filter.onPointerDown(2, 500);
      expect(filter.onPointerMove(1, 460), isNull);
      expect(filter.onPointerMove(2, 560), false);
    });

    test('movement by the first finger alone is re-baselined away', () {
      final filter = TwoFingerDragFilter();
      filter.onPointerDown(1, 400);
      expect(filter.onPointerMove(1, 200), isNull);
      filter.onPointerDown(2, 500);
      // Only 10px of movement while both fingers are down.
      expect(filter.onPointerMove(1, 190), isNull);
      expect(filter.onPointerMove(2, 490), isNull);
      // 60px more for both fingers while both are down: now it steps.
      expect(filter.onPointerMove(1, 130), isNull);
      expect(filter.onPointerMove(2, 430), true);
    });

    test('only one step per gesture; a new gesture can step again', () {
      final filter = TwoFingerDragFilter();
      filter.onPointerDown(1, 400);
      filter.onPointerDown(2, 500);
      expect(filter.onPointerMove(1, 300), true);
      expect(filter.onPointerMove(1, 100), isNull);
      filter.onPointerUp(1);
      expect(filter.onPointerMove(2, 400), isNull);
      filter.onPointerUp(2);
      filter.onPointerDown(3, 400);
      filter.onPointerDown(4, 500);
      expect(filter.onPointerMove(3, 300), true);
    });

    test('a cancelled pointer clears the gesture', () {
      final filter = TwoFingerDragFilter();
      filter.onPointerDown(1, 400);
      filter.onPointerDown(2, 500);
      filter.onPointerCancel(1);
      filter.onPointerCancel(2);
      expect(filter.pointerCount, 0);
      filter.onPointerDown(1, 400);
      expect(filter.onPointerMove(1, 100), isNull);
    });
  });

  group('FaceNavigator two-finger mode', () {
    Future<FaceController> controller() async {
      final controller = FaceController(
        settings: FakeFaceSettings(),
        idleFaces: const [
          IdleFaceInfo(id: 'clock1', title: 'Clock'),
          IdleFaceInfo(id: 'calendar', title: 'Calendar'),
          IdleFaceInfo(id: 'flow', title: 'Flow'),
        ],
      );
      await controller.load();
      // Calendar is availability-gated; mark it available so it
      // joins rotation in these tests.
      controller.setAvailable('calendar', true);
      controller.goToFace('calendar');
      return controller;
    }

    // Scrollable faces scroll vertically only, so a horizontal
    // drag is not internal input and now switches, like a
    // non-scrollable face. Previously this was blocked and only
    // two-finger drag could switch, which trapped the user on
    // Home Modular when two-finger drag failed on a real device.
    testWidgets('a single horizontal drag switches a scrollable face',
        (tester) async {
      final faces = await controller();
      await tester.pumpWidget(
        MaterialApp(
          home: FaceNavigator(
            faceController: faces,
            requiresTwoFingerDrag: true,
            child: const SizedBox(width: 400, height: 400),
          ),
        ),
      );
      await tester.fling(find.byType(SizedBox), const Offset(-200, 0), 1000);
      await tester.pump();
      expect(faces.currentId, 'flow');
    });

    testWidgets('a single drag still switches a non-scrollable face',
        (tester) async {
      final faces = await controller();
      faces.goToFace('clock1');
      await tester.pumpWidget(
        MaterialApp(
          home: FaceNavigator(
            faceController: faces,
            child: const SizedBox(width: 400, height: 400),
          ),
        ),
      );
      await tester.fling(find.byType(SizedBox), const Offset(-200, 0), 1000);
      await tester.pump();
      expect(faces.currentId, 'calendar');
    });

    testWidgets('a two-finger drag switches a scrollable face',
        (tester) async {
      final faces = await controller();
      await tester.pumpWidget(
        MaterialApp(
          home: FaceNavigator(
            faceController: faces,
            requiresTwoFingerDrag: true,
            child: const SizedBox(width: 400, height: 400),
          ),
        ),
      );
      // Distinct pointer ids: startGesture defaults both to 1, which
      // would look like a single pointer to the filter.
      final first = await tester.startGesture(
        const Offset(300, 200),
        pointer: 1,
      );
      await tester.pump();
      final second = await tester.startGesture(
        const Offset(350, 200),
        pointer: 2,
      );
      await tester.pump();
      await first.moveBy(const Offset(-60, 0));
      await tester.pump();
      await second.moveBy(const Offset(-60, 0));
      await tester.pump();
      await first.up();
      await second.up();
      // Flush the double-tap recognizer's pending timer, or the
      // test framework fails on teardown for a pending timer.
      await tester.pump(const Duration(milliseconds: 200));
      expect(faces.currentId, 'flow');
    });
  });
}
