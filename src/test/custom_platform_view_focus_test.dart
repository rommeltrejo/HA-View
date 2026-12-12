import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// The vendored Windows plugin is a transitive dependency (via
// flutter_inappwebview + pubspec_overrides); this test targets
// its HA View focus patch directly.
// ignore: depend_on_referenced_packages
import 'package:flutter_inappwebview_windows/src/in_app_webview/custom_platform_view.dart';

// Regression test for the Windows typing fix: MoveFocus must not
// run while a pointer is down. WebView2's internal window grabs
// Win32 focus and mouse capture when focus moves mid-click,
// wedging the click before button-up so the field never receives
// DOM focus and typing goes nowhere. The focus move is deferred
// until pointer-up, after the button-up is forwarded.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const managerChannel =
      MethodChannel('com.pichillilorenzo/flutter_inappwebview_manager');
  const viewChannel =
      MethodChannel('com.pichillilorenzo/custom_platform_view_7');
  const viewEvents =
      EventChannel('com.pichillilorenzo/custom_platform_view_7_events');

  final viewCalls = <String>[];

  setUp(() {
    viewCalls.clear();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(managerChannel, (call) async {
      if (call.method == 'createInAppWebView') return 7;
      return null;
    });
    messenger.setMockMethodCallHandler(viewChannel, (call) async {
      viewCalls.add(call.method);
      return null;
    });
    messenger.setMockStreamHandler(
      viewEvents,
      MockStreamHandler.inline(onListen: (args, sink) {}),
    );
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(managerChannel, null);
    messenger.setMockMethodCallHandler(viewChannel, null);
    messenger.setMockStreamHandler(viewEvents, null);
  });

  Future<void> pumpView(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 400,
          height: 300,
          child: CustomPlatformView(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('autofocus moves WebView focus at mount', (tester) async {
    await pumpView(tester);
    expect(viewCalls, contains('moveFocus'));
  });

  // Regression test for the tablet touch-keyboard flash:
  // MoveFocus hands OS focus to the WebView, the framework
  // parks Flutter focus on the root scope, and releasing
  // Win32 focus on that parking stole the keyboard straight
  // back out of the WebView (keyboard up, then gone).
  testWidgets('view unfocus parking does not release WebView focus',
      (tester) async {
    await pumpView(tester);
    viewCalls.clear();

    // Simulate the OS focus moving to the WebView window:
    // the Flutter view reports unfocused and focus parks.
    tester.binding.handleViewFocusChanged(
      const ui.ViewFocusEvent(
        viewId: 0,
        state: ui.ViewFocusState.unfocused,
        direction: ui.ViewFocusDirection.undefined,
      ),
    );
    await tester.pump();

    expect(viewCalls, isNot(contains('releaseFocus')),
        reason: 'parking after MoveFocus must not steal focus back');
  });

  testWidgets('a Flutter field taking focus releases WebView focus',
      (tester) async {
    final fieldFocus = FocusNode();
    addTearDown(fieldFocus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const SizedBox(
                width: 400,
                height: 200,
                child: CustomPlatformView(),
              ),
              TextField(focusNode: fieldFocus),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    viewCalls.clear();

    fieldFocus.requestFocus();
    await tester.pump();

    expect(viewCalls, contains('releaseFocus'),
        reason: 'a real node taking focus must hand keys back');
  });

  testWidgets('tap defers moveFocus until after button-up', (tester) async {
    await pumpView(tester);
    viewCalls.clear();

    final gesture = await tester.startGesture(const Offset(200, 150));
    await tester.pump();
    expect(viewCalls, isNot(contains('moveFocus')),
        reason: 'MoveFocus during pointer-down wedges the click');

    await gesture.up();
    await tester.pump();
    expect(viewCalls, contains('moveFocus'));
    final buttonUpIndex = viewCalls.lastIndexOf('setPointerButton');
    final moveFocusIndex = viewCalls.indexOf('moveFocus');
    expect(moveFocusIndex, greaterThan(buttonUpIndex),
        reason: 'focus move must land after the button-up');
  });
}
