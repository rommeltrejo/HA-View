import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/calendar_data.dart';

void main() {
  test('event time range is start - end in 12h, all day for all-day', () {
    final timed = CalendarEvent(
      id: 'x',
      calendarEntity: 'calendar.a',
      summary: 'Meeting',
      start: DateTime(2026, 10, 29, 9),
      end: DateTime(2026, 10, 29, 10),
      allDay: false,
      location: '',
    );
    // Times are stored as given; toLocal in this VM (UTC) keeps them.
    expect(formatEventTimeRange(timed), '9:00 AM - 10:00 AM');
    final allDay = CalendarEvent(
      id: 'y',
      calendarEntity: 'calendar.a',
      summary: 'Holiday',
      start: DateTime.utc(2026, 10, 29),
      end: DateTime.utc(2026, 10, 30),
      allDay: true,
      location: '',
    );
    expect(formatEventTimeRange(allDay), 'All day');
  });
}
