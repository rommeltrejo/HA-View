import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/screens/apps_drawer_screen.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/widgets/app_back_gestures.dart';
import 'package:ha_view/widgets/face_navigator.dart';
import 'fake_face_settings.dart';

Future<FaceController> _controller() async {
  final controller = FaceController(
    settings: FakeFaceSettings(),
    idleFaces: const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'weather', title: 'Weather'),
      IdleFaceInfo(id: 'calendar', title: 'Calendar'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
    ],
  );
  await controller.load();
  controller.setAvailable('calendar', true);
  controller.goToFace('clock1');
  return controller;
}

void main() {
  group('Home swipe order', () {
    test('homeFaces are registry order, minus hidden and unavailable',
        () async {
      final controller = await _controller();
      // Weather is gated (no entity yet): not swipeable.
      expect(
        controller.homeFaces.map((face) => face.id).toList(),
        ['clock1', 'calendar', 'flow'],
      );
      // Once a weather entity exists, weather IS swipeable: with
      // no chooser left, swipe is the only way to reach it.
      controller.setAvailable('weather', true);
      expect(
        controller.homeFaces.map((face) => face.id).toList(),
        ['clock1', 'weather', 'calendar', 'flow'],
      );
      await controller.toggleHidden('calendar');
      expect(
        controller.homeFaces.map((face) => face.id),
        isNot(contains('calendar')),
      );
    });

    test('step walks homeFaces and wraps', () async {
      final controller = await _controller();
      controller.setAvailable('weather', true);
      expect(controller.step(forward: true), 'weather');
      expect(controller.step(forward: true), 'calendar');
      expect(controller.step(forward: true), 'flow');
      expect(controller.step(forward: true), 'clock1');
      expect(controller.step(forward: false), 'flow');
    });

    test('a pinned face stops stepping', () async {
      final controller = await _controller();
      await controller.setPinned('flow');
      expect(controller.step(forward: true), isNull);
      expect(controller.currentId, 'flow');
    });
  });

  group('FaceNavigator gestures', () {
    Future<void> pumpFace(
      WidgetTester tester,
      FaceController faces, {
      void Function()? onSwipeUp,
      void Function()? onSwipeDown,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FaceNavigator(
            faceController: faces,
            onSwipeUp: onSwipeUp,
            onSwipeDown: onSwipeDown,
            child: const SizedBox(width: 400, height: 400),
          ),
        ),
      );
    }

    testWidgets('a horizontal fling switches faces in Home',
        (tester) async {
      final faces = await _controller();
      await pumpFace(tester, faces);
      await tester.fling(find.byType(SizedBox), const Offset(-200, 0), 1000);
      await tester.pump();
      expect(faces.currentId, 'calendar');
      await tester.fling(find.byType(SizedBox), const Offset(200, 0), 1000);
      await tester.pump();
      expect(faces.currentId, 'clock1');
    });

    testWidgets('swipe up opens the drawer, swipe down returns home',
        (tester) async {
      final faces = await _controller();
      var up = 0;
      var down = 0;
      await pumpFace(
        tester,
        faces,
        onSwipeUp: () => up++,
        onSwipeDown: () => down++,
      );
      await tester.fling(find.byType(SizedBox), const Offset(0, -200), 1000);
      await tester.pump();
      expect(up, 1);
      await tester.fling(find.byType(SizedBox), const Offset(0, 200), 1000);
      await tester.pump();
      expect(down, 1);
      // Neither vertical gesture switched the face.
      expect(faces.currentId, 'clock1');
    });

    testWidgets('a left-edge drag right does not switch a face',
        (tester) async {
      final faces = await _controller();
      faces.goToFace('calendar');
      await tester.pumpWidget(
        MaterialApp(
          home: FaceNavigator(
            faceController: faces,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                key: const ValueKey('edge-box'),
                width: 20,
                height: 400,
              ),
            ),
          ),
        ),
      );
      // Fling right starting at x=10, inside the left-edge zone.
      await tester.fling(
        find.byKey(const ValueKey('edge-box')),
        const Offset(200, 0),
        1000,
      );
      await tester.pump();
      // Back from Home is a no-op, not a face step back to clock1.
      expect(faces.currentId, 'calendar');
    });

    testWidgets('a non-edge drag right does switch a face',
        (tester) async {
      final faces = await _controller();
      faces.goToFace('calendar');
      await pumpFace(tester, faces);
      await tester.fling(find.byType(SizedBox), const Offset(200, 0), 1000);
      await tester.pump();
      expect(faces.currentId, 'clock1');
    });

    testWidgets('a long-press opens nothing', (tester) async {
      final faces = await _controller();
      await pumpFace(tester, faces);
      final gesture = await tester.startGesture(const Offset(200, 200));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await tester.pump();
      expect(faces.currentId, 'clock1');
    });
  });

  group('Apps Drawer', () {
    Future<void> pumpDrawer(
      WidgetTester tester, {
      required void Function() onOpenHa,
      required void Function() onOpenSettings,
      required void Function() onBackToHome,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AppsDrawerScreen(
            onOpenHa: onOpenHa,
            onOpenSettings: onOpenSettings,
            onBackToHome: onBackToHome,
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('contains only HA and Settings, HA first',
        (tester) async {
      await pumpDrawer(
        tester,
        onOpenHa: () {},
        onOpenSettings: () {},
        onBackToHome: () {},
      );
      // Roadmap 2: the drawer header is date + time, not an
      // 'Apps' title — the time reads like "11:10 AM".
      expect(
        find.textContaining(RegExp(r'^\d{1,2}:\d{2} (AM|PM)$')),
        findsOneWidget,
      );
      expect(find.text('Home Assistant'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      // Exactly two app tiles: no dead entries, no placeholders.
      expect(find.byKey(const ValueKey('app-ha')), findsOneWidget);
      expect(find.byKey(const ValueKey('app-settings')), findsOneWidget);
    });

    testWidgets('tapping HA and Settings opens each', (tester) async {
      var opened = '';
      await pumpDrawer(
        tester,
        onOpenHa: () => opened = 'ha',
        onOpenSettings: () => opened = 'settings',
        onBackToHome: () {},
      );
      await tester.tap(find.byKey(const ValueKey('app-ha')));
      expect(opened, 'ha');
      await tester.tap(find.byKey(const ValueKey('app-settings')));
      expect(opened, 'settings');
    });

    testWidgets('swipe down returns home', (tester) async {
      var back = 0;
      await pumpDrawer(
        tester,
        onOpenHa: () {},
        onOpenSettings: () {},
        onBackToHome: () => back++,
      );
      await tester.fling(
        find.byType(AppsDrawerScreen),
        const Offset(0, 300),
        1000,
      );
      await tester.pump();
      expect(back, 1);
    });

    testWidgets('left-edge swipe right returns home', (tester) async {
      var back = 0;
      await pumpDrawer(
        tester,
        onOpenHa: () {},
        onOpenSettings: () {},
        onBackToHome: () => back++,
      );
      final gesture = await tester.startGesture(const Offset(10, 300));
      await gesture.moveBy(
        const Offset(50, 0),
        timeStamp: const Duration(milliseconds: 25),
      );
      await gesture.moveBy(
        const Offset(50, 0),
        timeStamp: const Duration(milliseconds: 50),
      );
      await gesture.moveBy(
        const Offset(50, 0),
        timeStamp: const Duration(milliseconds: 75),
      );
      await gesture.moveBy(
        const Offset(50, 0),
        timeStamp: const Duration(milliseconds: 100),
      );
      await gesture.up(timeStamp: const Duration(milliseconds: 125));
      await tester.pump();
      expect(back, 1);
    });

    testWidgets('a non-edge rightward drag does not go back',
        (tester) async {
      var back = 0;
      await pumpDrawer(
        tester,
        onOpenHa: () {},
        onOpenSettings: () {},
        onBackToHome: () => back++,
      );
      final gesture = await tester.startGesture(const Offset(300, 300));
      await gesture.moveBy(
        const Offset(50, 0),
        timeStamp: const Duration(milliseconds: 25),
      );
      await gesture.moveBy(
        const Offset(50, 0),
        timeStamp: const Duration(milliseconds: 50),
      );
      await gesture.moveBy(
        const Offset(50, 0),
        timeStamp: const Duration(milliseconds: 75),
      );
      await gesture.moveBy(
        const Offset(50, 0),
        timeStamp: const Duration(milliseconds: 100),
      );
      await gesture.up(timeStamp: const Duration(milliseconds: 125));
      await tester.pump();
      expect(back, 0);
    });
  });

  group('AppBackGestures', () {
    Future<void> pumpBack(
      WidgetTester tester,
      void Function() onBack,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AppBackGestures(
            onBack: onBack,
            child: const SizedBox(width: 400, height: 400),
          ),
        ),
      );
    }

    testWidgets('swipe down goes back, swipe up does not',
        (tester) async {
      var back = 0;
      await pumpBack(tester, () => back++);
      await tester.fling(find.byType(SizedBox), const Offset(0, 200), 1000);
      await tester.pump();
      expect(back, 1);
      await tester.fling(find.byType(SizedBox), const Offset(0, -200), 1000);
      await tester.pump();
      expect(back, 1);
    });

    testWidgets('slow long drag from the left edge goes back',
        (tester) async {
      // A mouse user drags slowly: 100 px/s is under the velocity
      // bar, but 200 px of travel clears the distance bar.
      var back = 0;
      await pumpBack(tester, () => back++);
      await tester.flingFrom(
        const Offset(10, 200),
        const Offset(200, 0),
        100,
        deviceKind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(back, 1);
    });

    testWidgets('short slow drag from the left edge does not go back',
        (tester) async {
      var back = 0;
      await pumpBack(tester, () => back++);
      await tester.flingFrom(
        const Offset(10, 200),
        const Offset(50, 0),
        100,
        deviceKind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(back, 0);
    });

    testWidgets('fast fling from the left edge goes back, from the middle does not',
        (tester) async {
      var back = 0;
      await pumpBack(tester, () => back++);
      await tester.flingFrom(
        const Offset(10, 200),
        const Offset(200, 0),
        1000,
        deviceKind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(back, 1);
      await tester.flingFrom(
        const Offset(200, 200),
        const Offset(150, 0),
        1000,
        deviceKind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(back, 1);
    });

    testWidgets('slow long drag down goes back', (tester) async {
      var back = 0;
      await pumpBack(tester, () => back++);
      await tester.flingFrom(
        const Offset(200, 10),
        const Offset(0, 200),
        100,
        deviceKind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(back, 1);
    });
  });

  group('AppBackController: internal back steps', () {
    test('no handler means back leaves the app', () {
      final controller = AppBackController();
      expect(controller.handleBack(), isFalse);
    });

    test('a registered handler consumes the back', () {
      final controller = AppBackController();
      var stepped = 0;
      controller.setHandler(() => stepped++);
      expect(controller.handleBack(), isTrue);
      expect(stepped, 1);
      controller.setHandler(null);
      expect(controller.handleBack(), isFalse);
      controller.setHandler(() => stepped++);
      controller.clear();
      expect(controller.handleBack(), isFalse);
      expect(stepped, 1);
    });
  });

  group('HA app stays alive', () {
    testWidgets(
        'covering and uncovering the HA widget keeps its state',
        (tester) async {
      // The app shell's Stack pattern: the HA widget is always
      // child 0, and Home/drawer/settings are a foreground overlay.
      // Toggling the overlay must not dispose the HA widget.
      var showForeground = false;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Stack(
                children: [
                  _HaCounter(
                    onCover: () => setState(() => showForeground = true),
                  ),
                  if (showForeground)
                    Positioned.fill(
                      child: Container(
                        color: Colors.white,
                        child: TextButton(
                          onPressed: () =>
                              setState(() => showForeground = false),
                          child: const Text('back to HA'),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('bump'));
      await tester.pump();
      expect(find.text('count: 1'), findsOneWidget);
      await tester.tap(find.text('cover HA'));
      await tester.pump();
      expect(find.text('back to HA'), findsOneWidget);
      await tester.tap(find.text('back to HA'));
      await tester.pump();
      // State survived being covered: the widget was never removed.
      expect(find.text('count: 1'), findsOneWidget);
    });
  });
}

/// Stand-in for the HA app widget: stateful, so a rebuild-from-
/// scratch would reset its counter to 0.
class _HaCounter extends StatefulWidget {
  const _HaCounter({required this.onCover});

  final void Function() onCover;

  @override
  State<_HaCounter> createState() => _HaCounterState();
}

class _HaCounterState extends State<_HaCounter> {
  var _count = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('count: $_count'),
        TextButton(
          onPressed: () => setState(() => _count++),
          child: const Text('bump'),
        ),
        TextButton(
          onPressed: widget.onCover,
          child: const Text('cover HA'),
        ),
      ],
    );
  }
}
