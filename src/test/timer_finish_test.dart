import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/timer_face.dart';
import 'package:ha_view/services/app_theme.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';

TimerEntity _timer({
  required String entityId,
  required String name,
  required String state,
  int? finishesAtMs,
  double? remainingSeconds,
}) {
  return TimerEntity(
    entityId: entityId,
    name: name,
    state: state,
    durationSeconds: 600,
    remainingSeconds: remainingSeconds,
    finishesAtMs: finishesAtMs,
  );
}

void main() {
  group('Timer finish and creation', () {
    Future<void> pumpTimerView(
      WidgetTester tester,
      TimerController controller,
    ) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.light.themeData,
          darkTheme: AppPalette.dark.themeData,
          themeMode: ThemeMode.light,
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 600,
              child: TimerView(timerController: controller),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('a finished timer holds Done until dismissed', (
      tester,
    ) async {
      final controller = TimerController();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      controller.setTimers([
        _timer(
          entityId: 'timer.eggs',
          name: 'Eggs',
          state: 'active',
          finishesAtMs: nowMs + 4000,
          remainingSeconds: 4,
        ),
      ]);
      await pumpTimerView(tester, controller);
      expect(find.text('Done'), findsNothing);
      // The next poll reports it idle: it finished.
      controller.setTimers([
        _timer(entityId: 'timer.eggs', name: 'Eggs', state: 'idle'),
      ]);
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Eggs'), findsOneWidget);
      expect(find.text('Dismiss'), findsOneWidget);
      await tester.tap(find.text('Dismiss'));
      await tester.pump();
      expect(find.text('Done'), findsNothing);
      expect(controller.finished, isEmpty);
    });

    testWidgets('New timer sheet starts the idle timer', (tester) async {
      final controller = TimerController();
      controller.setTimers([
        _timer(entityId: 'timer.eggs', name: 'Eggs', state: 'idle'),
      ]);
      String? startedId;
      int? startedDuration;
      controller.onStartTimer = (id, seconds) {
        startedId = id;
        startedDuration = seconds;
      };
      await pumpTimerView(tester, controller);
      await tester.tap(find.byKey(const ValueKey('timer-new')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('New timer'), findsOneWidget);
      expect(find.byType(CupertinoTimerPicker), findsOneWidget);
      expect(find.text('Starts Eggs'), findsOneWidget);
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(startedId, 'timer.eggs');
      // The sheet defaults to 5 minutes.
      expect(startedDuration, 300);
      expect(
        controller.timers.single.state,
        'active',
      );
    });

    testWidgets('New timer sheet explains itself with no idle timer', (
      tester,
    ) async {
      final controller = TimerController();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      controller.setTimers([
        _timer(
          entityId: 'timer.eggs',
          name: 'Eggs',
          state: 'active',
          finishesAtMs: nowMs + 60000,
          remainingSeconds: 60,
        ),
      ]);
      await pumpTimerView(tester, controller);
      await tester.tap(find.byKey(const ValueKey('timer-new')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('New timer'), findsOneWidget);
      expect(
        find.textContaining('No timer is set up in Home Assistant yet'),
        findsOneWidget,
      );
      expect(find.text('Start'), findsNothing);
    });
  });
}
