
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/face_controller.dart';
import 'package:ha_view/widgets/face_navigator.dart';
import 'fake_face_settings.dart';

Future<FaceController> _controller() async {
  final faces = FaceController(
    settings: FakeFaceSettings(),
    idleFaces: const [
      IdleFaceInfo(id: 'clock1', title: 'Clock'),
      IdleFaceInfo(id: 'calendar', title: 'Calendar'),
      IdleFaceInfo(id: 'flow', title: 'Flow'),
    ],
  );
  await faces.load();
  faces.setAvailable('calendar', true);
  faces.goToFace('calendar');
  return faces;
}

void main() {
  testWidgets('trackpad pan-zoom left steps a scrollable face', (tester) async {
    final faces = await _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: FaceNavigator(
          faceController: faces,
          requiresTwoFingerDrag: true,
          child: const SizedBox(width: 400, height: 400),
        ),
      ),
    );
    tester.binding.handlePointerEvent(
      const PointerPanZoomStartEvent(position: Offset(200, 200)),
    );
    await tester.pump();
    tester.binding.handlePointerEvent(
      const PointerPanZoomUpdateEvent(
        position: Offset(150, 200),
        pan: Offset(-50, 0),
        panDelta: Offset(-50, 0),
        scale: 1,
        rotation: 0,
      ),
    );
    await tester.pump();
    tester.binding.handlePointerEvent(
      const PointerPanZoomEndEvent(position: Offset(150, 200)),
    );
    await tester.pump();
    expect(faces.currentId, 'flow');
  });

  testWidgets('text under a transparent Material has no underline',
      (tester) async {
    TextStyle? captured;
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          color: Colors.transparent,
          child: Builder(
            builder: (context) {
              captured = DefaultTextStyle.of(context).style;
              return const Text('Hello');
            },
          ),
        ),
      ),
    );
    expect(captured, isNotNull);
    expect(captured!.decoration, isNot(TextDecoration.underline));
  });

  testWidgets('a single horizontal drag switches a scrollable face',
      (tester) async {
    final faces = await _controller();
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

  testWidgets('a two-finger drag steps only once, not via drag too',
      (tester) async {
    final faces = await _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: FaceNavigator(
          faceController: faces,
          requiresTwoFingerDrag: true,
          child: const SizedBox(width: 400, height: 400),
        ),
      ),
    );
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
    await tester.pump(const Duration(milliseconds: 200));
    // One step: calendar -> flow, not a second step to clock1.
    expect(faces.currentId, 'flow');
  });
}
