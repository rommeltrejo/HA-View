import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/alarm_controller.dart';
import 'package:ha_view/services/alarm_schedule.dart';

void main() {
  group('nextAlarmFireTime', () {
    test('later today stays today', () {
      final now = DateTime(2026, 11, 10, 6, 0);
      expect(nextAlarmFireTime(7 * 60, now), DateTime(2026, 11, 10, 7, 0));
    });

    test('earlier today moves to tomorrow', () {
      final now = DateTime(2026, 11, 10, 8, 0);
      expect(nextAlarmFireTime(7 * 60, now), DateTime(2026, 11, 11, 7, 0));
    });

    test('exactly now moves to tomorrow (no schedule in the past)', () {
      final now = DateTime(2026, 11, 10, 7, 0);
      expect(nextAlarmFireTime(7 * 60, now), DateTime(2026, 11, 11, 7, 0));
    });

    test('midnight rolls to the next day', () {
      final now = DateTime(2026, 11, 10, 23, 30);
      expect(nextAlarmFireTime(0, now), DateTime(2026, 11, 11, 0, 0));
    });

    test('out-of-range input is clamped', () {
      final now = DateTime(2026, 11, 10, 6, 0);
      expect(nextAlarmFireTime(2000, now), DateTime(2026, 11, 10, 23, 59));
    });
  });

  group('AlarmController snooze', () {
    AlarmController controllerWithFiringAlarm() {
      final controller = AlarmController();
      final now = DateTime.now();
      controller.addAlarm(
        timeMinutes: now.hour * 60 + now.minute,
        label: 'Wake up',
      );
      return controller;
    }

    test('snooze silences the alert until 9 minutes later', () {
      final controller = controllerWithFiringAlarm();
      final now = DateTime.now();
      expect(controller.activeAlarmAt(now), isNotNull);
      controller.snoozeActive();
      // Same minute, right after snoozing: silent.
      expect(controller.activeAlarmAt(DateTime.now()), isNull);
      // At the snooze time it fires again, for one minute.
      final snoozed = controller.snoozes.values.single;
      expect(controller.activeAlarmAt(snoozed), isNotNull);
      expect(
        controller.activeAlarmAt(snoozed.add(const Duration(seconds: 61))),
        isNull,
      );
    });

    test('dismiss after a snooze firing ends it for today', () {
      final controller = controllerWithFiringAlarm();
      final now = DateTime.now();
      final minute = now.hour * 60 + now.minute;
      controller.snoozeActive();
      final snoozed = controller.snoozes.values.single;
      expect(controller.activeAlarmAt(snoozed), isNotNull);
      controller.dismissActive(snoozed);
      expect(controller.activeAlarmAt(snoozed), isNull);
      // The day after the dismissal it fires again: a
      // dismissal lasts only the day it was made. The
      // dismissal day is the snooze's day — snoozing at
      // 23:55 fires at 00:04 the NEXT day, so probing
      // "tomorrow" from now would land on the dismissal
      // day itself and still be dismissed.
      final dayAfterDismissal =
          DateTime(snoozed.year, snoozed.month, snoozed.day)
              .add(Duration(days: 1, minutes: minute));
      expect(controller.activeAlarmAt(dayAfterDismissal), isNotNull);
    });

    test('snooze across midnight fires the next day, dismissal '
        'is that next day', () {
      // 23:00 + 1 hour is the next day, not the current day:
      // a 23:55 alarm snoozed at 23:55 fires at 00:04
      // tomorrow, and dismissing it there dismisses it for
      // tomorrow (so tomorrow 23:55 stays silent, the day
      // after fires).
      final controller = AlarmController();
      controller.addAlarm(timeMinutes: 23 * 60 + 55, label: 'Late');
      final at = DateTime(2026, 11, 10, 23, 55);
      expect(controller.activeAlarmAt(at), isNotNull);
      controller.snoozeActive(at);
      final snoozed = controller.snoozes.values.single;
      expect(snoozed, DateTime(2026, 11, 11, 0, 4));
      expect(controller.activeAlarmAt(snoozed), isNotNull);
      controller.dismissActive(snoozed);
      expect(
        controller.activeAlarmAt(DateTime(2026, 11, 11, 23, 55)),
        isNull,
      );
      expect(
        controller.activeAlarmAt(DateTime(2026, 11, 12, 23, 55)),
        isNotNull,
      );
    });

    test('snooze is a no-op with no active alarm', () {
      final controller = AlarmController();
      expect(() => controller.snoozeActive(), returnsNormally);
      expect(controller.snoozes, isEmpty);
    });

    test('setSnoozes prunes unknown alarms and spent snoozes', () {
      final controller = AlarmController();
      final alarm = controller.addAlarm(timeMinutes: 7 * 60);
      final now = DateTime.now();
      controller.setSnoozes({
        alarm.id: now.add(const Duration(minutes: 9)),
        'gone': now.add(const Duration(minutes: 9)),
        'spent': now.subtract(const Duration(minutes: 30)),
      });
      expect(controller.snoozes.keys, [alarm.id]);
    });

    test('removing an alarm drops its snooze', () {
      final controller = controllerWithFiringAlarm();
      final alarm = controller.alarms.first;
      controller.snoozeActive();
      expect(controller.snoozes, isNotEmpty);
      controller.removeAlarm(alarm.id);
      expect(controller.snoozes, isEmpty);
    });
  });

  group('AlarmController updateAlarm', () {
    test('changes time and label, clears dismissal on time change', () {
      final controller = AlarmController();
      final now = DateTime.now();
      final alarm = controller.addAlarm(
        timeMinutes: now.hour * 60 + now.minute,
        label: 'Old',
      );
      controller.dismissActive();
      expect(controller.activeAlarmAt(now), isNull);
      // Same minute, new label only: still dismissed today.
      controller.updateAlarm(alarm.id, label: 'New');
      expect(controller.activeAlarmAt(now), isNull);
      expect(controller.alarms.first.label, 'New');
      // New time: re-armed, fires at the new minute.
      final later = (now.hour * 60 + now.minute + 30) % 1440;
      controller.updateAlarm(alarm.id, timeMinutes: later);
      final fireDay = DateTime(now.year, now.month, now.day);
      final fireAt = fireDay.add(Duration(minutes: later));
      final probe = later > now.hour * 60 + now.minute
          ? fireAt
          : fireAt.add(const Duration(days: 1));
      expect(controller.activeAlarmAt(probe), isNotNull);
    });

    test('no-op when nothing changes or alarm is absent', () {
      final controller = AlarmController();
      final alarm = controller.addAlarm(timeMinutes: 7 * 60);
      var notified = false;
      controller.addListener(() => notified = true);
      controller.updateAlarm(alarm.id, timeMinutes: 7 * 60);
      expect(notified, isFalse);
      controller.updateAlarm('missing', timeMinutes: 8 * 60);
      expect(notified, isFalse);
    });

    test('throws on an out-of-range time', () {
      final controller = AlarmController();
      final alarm = controller.addAlarm(timeMinutes: 7 * 60);
      expect(
        () => controller.updateAlarm(alarm.id, timeMinutes: 1440),
        throwsRangeError,
      );
    });
  });
}
