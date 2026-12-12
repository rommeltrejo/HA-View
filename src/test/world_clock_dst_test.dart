import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/world_clock_controller.dart';
import 'package:ha_view/services/world_clock_data.dart';

void main() {
  group('World Clock DST', () {
    test('winter and summer offsets for every DST zone', () {
      final winter = DateTime.utc(2026, 1, 15, 12);
      final summer = DateTime.utc(2026, 7, 15, 12);
      expect(offsetMinutesAt(winter, 'America/New_York'), -300);
      expect(offsetMinutesAt(summer, 'America/New_York'), -240);
      expect(offsetMinutesAt(winter, 'America/Chicago'), -360);
      expect(offsetMinutesAt(summer, 'America/Chicago'), -300);
      expect(offsetMinutesAt(winter, 'America/Denver'), -420);
      expect(offsetMinutesAt(summer, 'America/Denver'), -360);
      expect(offsetMinutesAt(winter, 'America/Los_Angeles'), -480);
      expect(offsetMinutesAt(summer, 'America/Los_Angeles'), -420);
      expect(offsetMinutesAt(winter, 'Europe/London'), 0);
      expect(offsetMinutesAt(summer, 'Europe/London'), 60);
      expect(offsetMinutesAt(winter, 'Europe/Paris'), 60);
      expect(offsetMinutesAt(summer, 'Europe/Paris'), 120);
      // Sydney is southern hemisphere: DST in January, not July.
      expect(offsetMinutesAt(winter, 'Australia/Sydney'), 660);
      expect(offsetMinutesAt(summer, 'Australia/Sydney'), 600);
    });

    test('non-DST zones never shift', () {
      for (final zone in ['UTC', 'America/El_Salvador', 'Asia/Tokyo']) {
        expect(
          offsetMinutesAt(DateTime.utc(2026, 1, 15, 12), zone),
          offsetMinutesAt(DateTime.utc(2026, 7, 15, 12), zone),
        );
      }
      expect(offsetMinutesAt(DateTime.utc(2026, 7, 15, 12), 'UTC'), 0);
      expect(
        offsetMinutesAt(DateTime.utc(2026, 7, 15, 12), 'Asia/Tokyo'),
        540,
      );
    });

    test('US transitions 2026: New York Mar 8 and Nov 1', () {
      expect(
        offsetMinutesAt(DateTime.utc(2026, 3, 8, 6, 59), 'America/New_York'),
        -300,
      );
      expect(
        offsetMinutesAt(DateTime.utc(2026, 3, 8, 7), 'America/New_York'),
        -240,
      );
      expect(
        offsetMinutesAt(DateTime.utc(2026, 11, 1, 5, 59), 'America/New_York'),
        -240,
      );
      expect(
        offsetMinutesAt(DateTime.utc(2026, 11, 1, 6), 'America/New_York'),
        -300,
      );
    });

    test('EU transitions 2026: London and Paris Mar 29 and Oct 25', () {
      expect(offsetMinutesAt(DateTime.utc(2026, 3, 29, 0, 59), 'Europe/London'), 0);
      expect(offsetMinutesAt(DateTime.utc(2026, 3, 29, 1), 'Europe/London'), 60);
      expect(offsetMinutesAt(DateTime.utc(2026, 10, 25, 0, 59), 'Europe/London'), 60);
      expect(offsetMinutesAt(DateTime.utc(2026, 10, 25, 1), 'Europe/London'), 0);
      expect(offsetMinutesAt(DateTime.utc(2026, 3, 29, 0, 59), 'Europe/Paris'), 60);
      expect(offsetMinutesAt(DateTime.utc(2026, 3, 29, 1), 'Europe/Paris'), 120);
      expect(offsetMinutesAt(DateTime.utc(2026, 10, 25, 0, 59), 'Europe/Paris'), 120);
      expect(offsetMinutesAt(DateTime.utc(2026, 10, 25, 1), 'Europe/Paris'), 60);
    });

    test('Sydney transitions 2026: ends Apr 5, starts Oct 4', () {
      expect(
        offsetMinutesAt(DateTime.utc(2026, 4, 4, 15, 59), 'Australia/Sydney'),
        660,
      );
      expect(
        offsetMinutesAt(DateTime.utc(2026, 4, 4, 16), 'Australia/Sydney'),
        600,
      );
      expect(
        offsetMinutesAt(DateTime.utc(2026, 10, 3, 15, 59), 'Australia/Sydney'),
        600,
      );
      expect(
        offsetMinutesAt(DateTime.utc(2026, 10, 3, 16), 'Australia/Sydney'),
        660,
      );
    });

    test('timeInZone applies DST and day/night follows local hour', () {
      // 12:00 UTC in July is 08:00 in New York (day).
      expect(
        timeInZone(DateTime.utc(2026, 7, 15, 12), 'America/New_York').hour,
        8,
      );
      expect(
        isDaytimeInZone(DateTime.utc(2026, 7, 15, 12), 'America/New_York'),
        isTrue,
      );
      // 02:00 UTC in January is 21:00 the previous day in New York.
      expect(
        isDaytimeInZone(DateTime.utc(2026, 1, 15, 2), 'America/New_York'),
        isFalse,
      );
    });

    test('WorldClockController moveZone reorders and ignores bad moves', () {
      final controller = WorldClockController();
      controller.setZones(['UTC', 'Europe/London', 'Asia/Tokyo']);
      controller.moveZone(0, 2);
      expect(controller.zones, ['Europe/London', 'Asia/Tokyo', 'UTC']);
      controller.moveZone(5, 0);
      controller.moveZone(0, 0);
      expect(controller.zones, ['Europe/London', 'Asia/Tokyo', 'UTC']);
    });
  });
}
