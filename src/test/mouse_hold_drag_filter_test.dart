import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/services/mouse_hold_drag_filter.dart';
import 'package:ha_view/widgets/face_navigator.dart';
import 'fake_face_settings.dart';

void main() {
  group('MouseHoldDragFilter', () {
    test('mouse hold-release opens the chooser', () {
      final filter = MouseHoldDragFilter();
      expect(
        filter.onDown(1, isMouse: true, position: const Offset(300, 200)),
        isTrue,
      );
      expect(filter.onHoldElapsed(), MouseHoldDragAction.none);
      expect(filter.onUp(1), MouseHoldDragAction.openChooser);
    });

    test('mouse hold-drag left steps forward, once', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: true, position: const Offset(300, 200));
      filter.onHoldElapsed();
      expect(
        filter.onMove(1, const Offset(240, 200)),
        MouseHoldDragAction.stepForward,
      );
      expect(filter.onMove(1, const Offset(100, 200)), MouseHoldDragAction.none);
      expect(filter.onUp(1), MouseHoldDragAction.none);
    });

    test('mouse hold-drag right steps back', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: true, position: const Offset(300, 200));
      filter.onHoldElapsed();
      expect(
        filter.onMove(1, const Offset(360, 200)),
        MouseHoldDragAction.stepBack,
      );
    });

    test('mouse hold-drag below the threshold steps nothing', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: true, position: const Offset(300, 200));
      filter.onHoldElapsed();
      expect(filter.onMove(1, const Offset(330, 200)), MouseHoldDragAction.none);
    });

    test('ordinary mouse click-drag before the hold never switches', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: true, position: const Offset(300, 200));
      // Movement before the hold cancels the gesture outright.
      expect(filter.onMove(1, const Offset(200, 200)), MouseHoldDragAction.none);
      expect(filter.onHoldElapsed(), MouseHoldDragAction.none);
      expect(filter.onUp(1), MouseHoldDragAction.none);
    });

    test('mouse hold then vertical scroll does not open the chooser', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: true, position: const Offset(300, 200));
      filter.onHoldElapsed();
      expect(filter.onMove(1, const Offset(300, 300)), MouseHoldDragAction.none);
      expect(filter.onUp(1), MouseHoldDragAction.none);
    });

    test('mouse click without a hold does nothing', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: true, position: const Offset(300, 200));
      expect(filter.onUp(1), MouseHoldDragAction.none);
    });

    test('touch long-press fires the chooser at the hold, not on release',
        () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: false, position: const Offset(300, 200));
      expect(filter.onHoldElapsed(), MouseHoldDragAction.openChooser);
      expect(filter.onUp(1), MouseHoldDragAction.none);
    });

    test('touch movement before the hold cancels the long-press', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: false, position: const Offset(300, 200));
      filter.onMove(1, const Offset(200, 200));
      expect(filter.onHoldElapsed(), MouseHoldDragAction.none);
      expect(filter.onUp(1), MouseHoldDragAction.none);
    });

    test('a second pointer cancels the hold', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: false, position: const Offset(300, 200));
      expect(
        filter.onDown(2, isMouse: false, position: const Offset(350, 200)),
        isFalse,
      );
      expect(filter.onHoldElapsed(), MouseHoldDragAction.none);
    });

    test('moves for an untracked pointer are ignored', () {
      final filter = MouseHoldDragFilter();
      filter.onDown(1, isMouse: true, position: const Offset(300, 200));
      filter.onHoldElapsed();
      expect(filter.onMove(9, const Offset(100, 200)), MouseHoldDragAction.none);
      expect(filter.onUp(9), MouseHoldDragAction.none);
      // The tracked pointer still works afterwards.
      expect(filter.onUp(1), MouseHoldDragAction.openChooser);
    });
  });

  group('FaceNavigator mouse hold-drag', () {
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
      controller.setAvailable('calendar', true);
      controller.goToFace('calendar');
      return controller;
    }

    Future<void> pumpFace(WidgetTester tester, FaceController faces) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FaceNavigator(
            faceController: faces,
            requiresTwoFingerDrag: true,
            child: const SizedBox(width: 400, height: 400),
          ),
        ),
      );
    }

    testWidgets('mouse hold-drag left switches a scrollable face',
        (tester) async {
      final faces = await controller();
      await pumpFace(tester, faces);
      final gesture = await tester.startGesture(
        const Offset(300, 200),
        pointer: 1,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(MouseHoldDragFilter.holdDuration);
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(faces.currentId, 'flow');
    });

    testWidgets('mouse hold-release opens nothing',
        (tester) async {
      final faces = await controller();
      await pumpFace(tester, faces);
      final gesture = await tester.startGesture(
        const Offset(300, 200),
        pointer: 1,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(MouseHoldDragFilter.holdDuration);
      await gesture.up();
      await tester.pump();
      expect(faces.currentId, 'calendar');
    });

    testWidgets('mouse ordinary drag does not switch faces',
        (tester) async {
      final faces = await controller();
      await pumpFace(tester, faces);
      // An immediate drag, with no hold first: ordinary click-drag.
      final gesture = await tester.startGesture(
        const Offset(300, 200),
        pointer: 1,
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(const Offset(-200, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(faces.currentId, 'calendar');
    });

    testWidgets(
        'touch long-press opens nothing on a scrollable face',
        (tester) async {
      final faces = await controller();
      await pumpFace(tester, faces);
      final gesture = await tester.startGesture(
        const Offset(300, 200),
        pointer: 1,
      );
      await tester.pump(MouseHoldDragFilter.holdDuration);
      await gesture.up();
      await tester.pump();
      expect(faces.currentId, 'calendar');
    });
  });
}
