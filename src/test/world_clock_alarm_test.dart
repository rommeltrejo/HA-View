import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/alarm_controller.dart';
import 'package:ha_view/services/alarm_data.dart';
import 'package:ha_view/services/world_clock_controller.dart';
import 'package:ha_view/services/world_clock_data.dart';

void main() {
  group('world clock zones', () {
    test('validates IANA-shaped ids and UTC', () {
      expect(isValidZone('UTC'), isTrue);
      expect(isValidZone('America/New_York'), isTrue);
      expect(isValidZone('America/El_Salvador'), isTrue);
      expect(isValidZone('Europe/London'), isTrue);
      expect(isValidZone('Asia/Tokyo'), isTrue);
      expect(isValidZone('Australia/Sydney'), isTrue);
      expect(isValidZone(''), isFalse);
      expect(isValidZone('New_York'), isFalse);
      expect(isValidZone('America/'), isFalse);
      expect(isValidZone('/London'), isFalse);
      expect(isValidZone('America/New York'), isFalse);
    });

    test('labels are the city part with underscores as spaces', () {
      expect(zoneLabel('America/New_York'), 'New York');
      expect(zoneLabel('America/El_Salvador'), 'El Salvador');
      expect(zoneLabel('Europe/London'), 'London');
      expect(zoneLabel('UTC'), 'UTC');
    });

    test('converts offsets from UTC, DST applied', () {
      // January: standard time in the northern hemisphere;
      // Sydney is on daylight time (southern summer), so it
      // is UTC+11 in January, not its standard UTC+10.
      final noon = DateTime.utc(2026, 1, 15, 12, 0);
      expect(timeInZone(noon, 'UTC'), DateTime.utc(2026, 1, 15, 12, 0));
      expect(
        timeInZone(noon, 'America/New_York'),
        DateTime.utc(2026, 1, 15, 7, 0),
      );
      expect(
        timeInZone(noon, 'America/El_Salvador'),
        DateTime.utc(2026, 1, 15, 6, 0),
      );
      expect(
        timeInZone(noon, 'Europe/London'),
        DateTime.utc(2026, 1, 15, 12, 0),
      );
      expect(
        timeInZone(noon, 'Asia/Tokyo'),
        DateTime.utc(2026, 1, 15, 21, 0),
      );
      expect(
        timeInZone(noon, 'Australia/Sydney'),
        DateTime.utc(2026, 1, 15, 23, 0),
      );
    });

    test('zones outside the curated map fall back to UTC', () {
      final noon = DateTime.utc(2026, 1, 15, 12, 0);
      expect(isSupportedZone('America/Bogota'), isFalse);
      expect(timeInZone(noon, 'America/Bogota'), noon);
    });
  });

  group('world clock controller', () {
    test('defaults to UTC', () {
      expect(WorldClockController().zones, ['UTC']);
    });

    test('setZones validates, dedupes, and preserves order', () {
      final controller = WorldClockController();
      controller.setZones([
        'Europe/London',
        'not a zone',
        'Europe/London',
        'Asia/Tokyo',
      ]);
      expect(controller.zones, ['Europe/London', 'Asia/Tokyo']);
    });

    test('addZone ignores invalid ids and duplicates', () {
      final controller = WorldClockController();
      var notified = 0;
      controller.addListener(() => notified++);
      controller.addZone('bogus');
      controller.addZone('UTC');
      expect(controller.zones, ['UTC']);
      expect(notified, 0);
      controller.addZone('Europe/Paris');
      expect(controller.zones, ['UTC', 'Europe/Paris']);
      expect(notified, 1);
    });

    test('removeZone drops only that zone', () {
      final controller = WorldClockController();
      controller.setZones(['UTC', 'Asia/Tokyo']);
      controller.removeZone('UTC');
      expect(controller.zones, ['Asia/Tokyo']);
      controller.removeZone('UTC');
      expect(controller.zones, ['Asia/Tokyo']);
    });
  });

  group('alarm formatting', () {
    test('formats 12-hour H:MM AM/PM', () {
      expect(formatAlarmTime(0), '12:00 AM');
      expect(formatAlarmTime(5), '12:05 AM');
      expect(formatAlarmTime(60), '1:00 AM');
      expect(formatAlarmTime(720), '12:00 PM');
      expect(formatAlarmTime(780), '1:00 PM');
      expect(formatAlarmTime(1439), '11:59 PM');
    });
  });

  group('alarm JSON', () {
    test('round-trips through toJson/fromJson', () {
      const alarm = Alarm(
        id: 'a1',
        timeMinutes: 480,
        label: 'Wake up',
        enabled: false,
      );
      expect(Alarm.fromJson(alarm.toJson()), alarm);
    });

    test('tolerant parsing drops invalid entries', () {
      final parsed = Alarm.parseAlarmList([
        {'id': 'ok', 'timeMinutes': 480, 'label': 'Hi', 'enabled': true},
        {'id': '', 'timeMinutes': 480},
        {'id': 'bad-time', 'timeMinutes': 1440},
        {'id': 'bad-time-2', 'timeMinutes': '480'},
        {'timeMinutes': 480},
        'not a map',
        null,
        {'id': 'defaults', 'timeMinutes': 60},
      ]);
      expect(parsed.map((alarm) => alarm.id), ['ok', 'defaults']);
      expect(parsed.last.label, '');
      expect(parsed.last.enabled, isTrue);
      expect(Alarm.parseAlarmList('not a list'), isEmpty);
    });
  });

  group('alarm controller', () {
    test('alarms are sorted by time', () {
      final controller = AlarmController();
      controller.addAlarm(timeMinutes: 900, label: 'late');
      controller.addAlarm(timeMinutes: 300, label: 'early');
      expect(
        controller.alarms.map((alarm) => alarm.timeMinutes),
        [300, 900],
      );
    });

    test('add assigns unique ids; remove and toggle work', () {
      final controller = AlarmController();
      final first = controller.addAlarm(timeMinutes: 480, label: 'one');
      final second = controller.addAlarm(timeMinutes: 480, label: 'two');
      expect(first.id, isNot(equals(second.id)));
      controller.toggleAlarm(first.id, false);
      expect(
        controller.alarms
            .firstWhere((alarm) => alarm.id == first.id)
            .enabled,
        isFalse,
      );
      controller.removeAlarm(first.id);
      expect(
        controller.alarms.map((alarm) => alarm.id),
        [second.id],
      );
    });

    test('addAlarm rejects out-of-range minutes', () {
      final controller = AlarmController();
      expect(() => controller.addAlarm(timeMinutes: 1440), throwsRangeError);
      expect(() => controller.addAlarm(timeMinutes: -1), throwsRangeError);
    });

    test('activeAlarmAt fires at the right minute only', () {
      final controller = AlarmController();
      controller.addAlarm(timeMinutes: 480, label: 'eight');
      expect(controller.activeAlarmAt(DateTime(2026, 1, 15, 7, 59)), isNull);
      expect(
        controller.activeAlarmAt(DateTime(2026, 1, 15, 8, 0))?.label,
        'eight',
      );
      expect(controller.activeAlarmAt(DateTime(2026, 1, 15, 8, 1)), isNull);
    });

    test('disabled alarms never fire', () {
      final controller = AlarmController();
      final alarm = controller.addAlarm(timeMinutes: 480);
      controller.toggleAlarm(alarm.id, false);
      expect(controller.activeAlarmAt(DateTime(2026, 1, 15, 8, 0)), isNull);
    });

    test('dismissed alarm does not fire twice the same day', () {
      final controller = AlarmController();
      final now = DateTime.now();
      controller.addAlarm(
        timeMinutes: now.hour * 60 + now.minute,
        label: 'now',
      );
      expect(controller.activeAlarmAt(now), isNotNull);
      controller.dismissActive();
      expect(controller.activeAlarmAt(now), isNull);
      // ...but fires again the next day: a dismissal lasts one day.
      expect(
        controller.activeAlarmAt(now.add(const Duration(days: 1))),
        isNotNull,
      );
    });

    test('dismissActive with no active alarm is a no-op', () {
      final controller = AlarmController();
      controller.addAlarm(timeMinutes: 0);
      expect(() => controller.dismissActive(), returnsNormally);
    });

    test('one dismiss stops two alarms at the same minute', () {
      final controller = AlarmController();
      controller.addAlarm(timeMinutes: 8 * 60, label: 'First');
      controller.addAlarm(timeMinutes: 8 * 60, label: 'Second');
      final now = DateTime(2026, 1, 15, 8, 0);
      expect(controller.activeAlarmAt(now), isNotNull);
      controller.dismissActive(now);
      expect(controller.activeAlarmAt(now), isNull);
    });

    test('one snooze silences two alarms at the same minute', () {
      final controller = AlarmController();
      controller.addAlarm(timeMinutes: 8 * 60, label: 'First');
      controller.addAlarm(timeMinutes: 8 * 60, label: 'Second');
      final now = DateTime(2026, 1, 15, 8, 0);
      expect(controller.activeAlarmAt(now), isNotNull);
      controller.snoozeActive(now);
      expect(controller.activeAlarmAt(now), isNull);
      expect(controller.snoozes, hasLength(2));
      // Both fire again when the snooze time arrives.
      expect(
        controller.activeAlarmAt(now.add(const Duration(minutes: 9))),
        isNotNull,
      );
    });
  });
}
