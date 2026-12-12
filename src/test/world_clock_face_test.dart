import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/faces/world_clock_face.dart';
import 'package:ha_view/services/world_clock_data.dart';

void main() {
  group('World Clock face labels (Roadmap 2, photo style)', () {
    test('offset label is a signed H:MM string', () {
      final now = DateTime(2026, 10, 31, 15, 0);
      final label = offsetLabelVsLocal(now, 'Asia/Tokyo');
      expect(RegExp(r'^[+-]\d+:\d{2}$').hasMatch(label), isTrue);
    });

    test('day label matches the zone-vs-local date difference', () {
      final now = DateTime.now();
      final zoneDate = timeInZone(now.toUtc(), 'UTC');
      final localDay = DateTime(now.year, now.month, now.day);
      final zoneDay =
          DateTime(zoneDate.year, zoneDate.month, zoneDate.day);
      final diff = zoneDay.difference(localDay).inDays;
      final expected = diff == 0
          ? 'Today'
          : diff == 1
              ? 'Tomorrow'
              : diff == -1
                  ? 'Yesterday'
                  : '${zoneDate.month}/${zoneDate.day}';
      expect(dayLabelVsLocal(now, 'UTC'), expected);
    });

    test('face cap is four dials, like the photo', () {
      expect(WorldClockView.maxClocks, 4);
    });
  });
}
