import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/alarm_face.dart';
import 'package:ha_view/services/alarm_controller.dart';
import 'package:ha_view/widgets/app_back_gestures.dart';

// A trackpad click that jitters a pixel or two must still reach
// the button under it: the back-swipe recognizer waits 18px
// before it claims, for every pointer kind (2026-11-11: the
// firing alarm's Snooze and Dismiss went dead under the old
// GestureDetector drag callbacks, whose mouse slop is 1px).
void main() {
  group('AppBackGestures: clicks reach buttons', () {
    Future<AlarmController> pumpAlert(
      WidgetTester tester, {
      required void Function() onBack,
    }) async {
      final controller = AlarmController();
      final now = DateTime.now();
      controller.addAlarm(
        timeMinutes: now.hour * 60 + now.minute,
        label: 'Wake up',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppBackGestures(
              onBack: onBack,
              child: AlarmView(controller: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Dismiss'), findsOneWidget);
      return controller;
    }

    Future<void> click(
      WidgetTester tester,
      Offset center,
      PointerDeviceKind kind, {
      Offset jitter = Offset.zero,
    }) async {
      final gesture = await tester.startGesture(center, kind: kind);
      if (jitter != Offset.zero) {
        await gesture.moveBy(jitter);
      }
      await gesture.up();
      await tester.pump();
    }

    testWidgets('clean mouse click dismisses the firing alarm', (
      tester,
    ) async {
      var back = false;
      final controller = await pumpAlert(tester, onBack: () => back = true);
      await click(
        tester,
        tester.getCenter(find.text('Dismiss')),
        PointerDeviceKind.mouse,
      );
      expect(find.text('Dismiss'), findsNothing);
      expect(controller.activeAlarmAt(DateTime.now()), isNull);
      expect(back, isFalse);
    });

    testWidgets('mouse click with 2px jitter still dismisses', (
      tester,
    ) async {
      var back = false;
      final controller = await pumpAlert(tester, onBack: () => back = true);
      await click(
        tester,
        tester.getCenter(find.text('Dismiss')),
        PointerDeviceKind.mouse,
        jitter: const Offset(2, 0),
      );
      expect(find.text('Dismiss'), findsNothing);
      expect(controller.activeAlarmAt(DateTime.now()), isNull);
      expect(back, isFalse);
    });

    testWidgets('touch tap with 2px jitter still dismisses', (
      tester,
    ) async {
      var back = false;
      final controller = await pumpAlert(tester, onBack: () => back = true);
      await click(
        tester,
        tester.getCenter(find.text('Dismiss')),
        PointerDeviceKind.touch,
        jitter: const Offset(2, 0),
      );
      expect(find.text('Dismiss'), findsNothing);
      expect(controller.activeAlarmAt(DateTime.now()), isNull);
      expect(back, isFalse);
    });

    testWidgets('slow 20px drag on the button is a drag, not a tap',
        (tester) async {
      // Past the 18px dead zone the swipe claims the gesture,
      // so the tap is lost — but 20px slow is neither fast nor
      // far enough to go back, so nothing happens at all.
      var back = false;
      final controller = await pumpAlert(tester, onBack: () => back = true);
      final center = tester.getCenter(find.text('Dismiss'));
      final gesture = await tester.startGesture(
        center,
        kind: PointerDeviceKind.mouse,
      );
      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(const Offset(0, 5));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await gesture.up();
      await tester.pump();
      expect(find.text('Dismiss'), findsOneWidget);
      expect(controller.activeAlarmAt(DateTime.now()), isNotNull);
      expect(back, isFalse);
    });
  });

  group('AppBackGestures: inner scrollables still win', () {
    Future<ScrollController> pumpScrollable(
      WidgetTester tester, {
      required void Function() onBack,
    }) async {
      final scrollController = ScrollController();
      await tester.pumpWidget(
        MaterialApp(
          home: AppBackGestures(
            onBack: onBack,
            child: ListView.builder(
              controller: scrollController,
              itemCount: 50,
              itemBuilder: (context, index) =>
                  SizedBox(height: 100, child: Text('Item $index')),
            ),
          ),
        ),
      );
      scrollController.jumpTo(200);
      await tester.pump();
      return scrollController;
    }

    testWidgets('touch drag down scrolls the list, does not go back', (
      tester,
    ) async {
      var back = false;
      final scrollController = await pumpScrollable(
        tester,
        onBack: () => back = true,
      );
      final before = scrollController.offset;
      await tester.drag(find.byType(ListView), const Offset(0, 100));
      await tester.pump();
      expect(scrollController.offset, lessThan(before));
      expect(back, isFalse);
    });

    // No mouse variant: mouse is not a scroll drag device, so a
    // mouse drag down over a list is a back swipe, not a scroll
    // — covered by the drag-down tests in home_navigation.
  });
}
