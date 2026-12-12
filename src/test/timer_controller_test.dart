import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/ha_timer_adapter.dart';
import 'package:ha_view/services/ha_states_store.dart';

import 'fake_bridge_transport.dart';
import 'package:ha_view/services/timer_controller.dart';
import 'package:ha_view/services/timer_data.dart';

TimerEntity _timer({
  required String entityId,
  required String state,
  int? finishesAtMs,
  double? remainingSeconds,
}) {
  return TimerEntity(
    entityId: entityId,
    name: entityId,
    state: state,
    durationSeconds: 600,
    remainingSeconds: remainingSeconds,
    finishesAtMs: finishesAtMs,
  );
}

void main() {
  group('TimerController finish latch', () {
    test('an active timer going idle at its finish latches Done', () {
      final controller = TimerController();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      controller.setTimers([
        _timer(
          entityId: 'timer.eggs',
          state: 'active',
          finishesAtMs: nowMs + 4000,
          remainingSeconds: 4,
        ),
      ]);
      expect(controller.finished, isEmpty);
      // The next poll reports it idle: it finished.
      controller.setTimers([
        _timer(entityId: 'timer.eggs', state: 'idle'),
      ]);
      expect(controller.finished, {'timer.eggs'});
      expect(controller.finishedTimers.first.entityId, 'timer.eggs');
      controller.dismissFinished('timer.eggs');
      expect(controller.finished, isEmpty);
    });

    test('a timer cancelled from HA with minutes left never latches', () {
      final controller = TimerController();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      controller.setTimers([
        _timer(
          entityId: 'timer.eggs',
          state: 'active',
          finishesAtMs: nowMs + 600000,
          remainingSeconds: 600,
        ),
      ]);
      controller.setTimers([
        _timer(entityId: 'timer.eggs', state: 'idle'),
      ]);
      expect(controller.finished, isEmpty);
    });

    test('a timer cancelled from the app never latches', () {
      final controller = TimerController();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      controller.setTimers([
        _timer(
          entityId: 'timer.eggs',
          state: 'active',
          finishesAtMs: nowMs + 4000,
          remainingSeconds: 4,
        ),
      ]);
      controller.control('cancel', 'timer.eggs');
      expect(controller.timers, isEmpty);
      // The next poll reports the idle entity again.
      controller.setTimers([
        _timer(entityId: 'timer.eggs', state: 'idle'),
      ]);
      expect(controller.finished, isEmpty);
    });

    test('a paused timer going idle never latches', () {
      final controller = TimerController();
      controller.setTimers([
        _timer(
          entityId: 'timer.eggs',
          state: 'paused',
          remainingSeconds: 300,
        ),
      ]);
      controller.setTimers([
        _timer(entityId: 'timer.eggs', state: 'idle'),
      ]);
      expect(controller.finished, isEmpty);
    });
  });

  group('TimerController startTimer', () {
    test('starts an idle timer optimistically and calls the HA hook', () {
      final controller = TimerController();
      controller.setTimers([
        _timer(entityId: 'timer.eggs', state: 'idle'),
      ]);
      String? startedId;
      int? startedDuration;
      controller.onStartTimer = (id, seconds) {
        startedId = id;
        startedDuration = seconds;
      };
      controller.startTimer('timer.eggs', 300);
      expect(startedId, 'timer.eggs');
      expect(startedDuration, 300);
      final timer = controller.timers.single;
      expect(timer.state, 'active');
      expect(timer.durationSeconds, 300);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      expect(timer.finishesAtMs, greaterThan(nowMs));
      expect(
        timer.finishesAtMs! - nowMs,
        lessThanOrEqualTo(300000 + 1000),
      );
    });

    test('does nothing for an active timer or a zero duration', () {
      final controller = TimerController();
      controller.setTimers([
        _timer(
          entityId: 'timer.eggs',
          state: 'active',
          finishesAtMs:
              DateTime.now().millisecondsSinceEpoch + 60000,
        ),
        _timer(entityId: 'timer.oven', state: 'idle'),
      ]);
      var calls = 0;
      controller.onStartTimer = (_, _) => calls++;
      controller.startTimer('timer.eggs', 300);
      controller.startTimer('timer.oven', 0);
      controller.startTimer('timer.missing', 300);
      expect(calls, 0);
      expect(
        controller.timers
            .firstWhere((t) => t.entityId == 'timer.oven')
            .state,
        'idle',
      );
    });
  });

  group('timer.start duration formatting', () {
    test('startTimer sends timer.start with H:MM:SS duration', () async {
      final transport = FakeBridgeTransport();
      final store = HaStatesStore();
      final bridge = await testBridge(transport, store);
      final adapter = HaTimerAdapter(store: store, bridge: bridge);
      final start = adapter.startTimer('timer.eggs', 300);
      final script = transport.scriptContaining('callService');
      expect(script, contains('"timer"'));
      expect(script, contains('"start"'));
      expect(script, contains('timer.eggs'));
      expect(script, contains('0:05:00'));
      transport.respondLast('callService', null);
      await start;
      adapter.dispose();
      bridge.detach();
      store.dispose();
    });

    test('formats durations over an hour', () {
      expect(formatServiceDuration(3661), '1:01:01');
      expect(formatServiceDuration(59), '0:00:59');
      expect(formatServiceDuration(3600), '1:00:00');
    });
  });
}
