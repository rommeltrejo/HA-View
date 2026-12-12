import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/alarm_controller.dart';
import 'package:ha_view/services/alarm_data.dart';
import 'package:ha_view/services/ambient_controller.dart';
import 'package:ha_view/services/app_clock.dart';

void main() {
  group('injected clock', () {
    test('ambient mode follows the manual clock across midnight', () {
      final clock = ManualClock(DateTime(2026, 12, 7, 23, 55));
      final ambient = AmbientController(clock: clock);
      expect(ambient.mode, AmbientMode.near);

      clock.advance(const Duration(minutes: 3));
      ambient.tick();
      expect(ambient.mode, AmbientMode.far);

      clock.advance(const Duration(minutes: 10));
      ambient.tick();
      expect(ambient.mode, AmbientMode.aod);

      ambient.recordActivity();
      expect(ambient.mode, AmbientMode.near);
      ambient.dispose();
    });

    test('alarm snooze uses the manual clock', () {
      final clock = ManualClock(DateTime(2026, 12, 7, 7, 0));
      final alarms = AlarmController(clock: clock);
      alarms.setAlarms([
        const Alarm(id: 'a1', timeMinutes: 420, label: 'Wake'),
      ]);
      expect(alarms.activeAlarmAt(clock.now())?.id, 'a1');

      alarms.snoozeActive();
      expect(alarms.activeAlarmAt(clock.now()), isNull);
      expect(
        alarms.snoozes['a1'],
        DateTime(2026, 12, 7, 7, 9),
      );

      clock.advance(const Duration(minutes: 9));
      expect(alarms.activeAlarmAt(clock.now())?.id, 'a1');
      alarms.dispose();
    });
  });
}
