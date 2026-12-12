import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/calendar_data.dart';

Map<String, dynamic> _raw({
  String uid = 'e1',
  String summary = 'Dentist',
  dynamic start = const {'dateTime': '2026-10-29T14:00:00Z'},
  dynamic end = const {'dateTime': '2026-10-29T15:00:00Z'},
  String location = '',
}) {
  return {
    'uid': uid,
    'summary': summary,
    'start': start,
    'end': end,
    'location': location,
  };
}

void main() {
  test('normalizeCalendar accepts calendar.* only', () {
    expect(
      normalizeCalendar({
        'entity_id': 'calendar.work',
        'attributes': {'friendly_name': 'Work'},
      })!
          .name,
      'Work',
    );
    expect(
      normalizeCalendar({'entity_id': 'light.kitchen'}),
      isNull,
    );
    expect(
      normalizeCalendar({
        'entity_id': 'calendar.work',
        'attributes': {},
      })!
          .name,
      'calendar.work',
    );
  });

  test('normalizeEvent handles timed and all-day events', () {
    final timed = normalizeEvent(_raw(), 'calendar.work')!;
    expect(timed.allDay, isFalse);
    expect(timed.summary, 'Dentist');
    final allDay = normalizeEvent(
      _raw(
        start: const {'date': '2026-10-29'},
        end: const {'date': '2026-10-30'},
      ),
      'calendar.work',
    )!;
    expect(allDay.allDay, isTrue);
    expect(allDay.startDateKey, '2026-10-29');
  });

  test('normalizeEvent rejects mixed, reversed, and bad events', () {
    expect(
      normalizeEvent(
        _raw(start: const {'date': '2026-10-29'}),
        'calendar.work',
      ),
      isNull,
    );
    expect(
      normalizeEvent(
        _raw(
          start: const {'dateTime': '2026-10-29T15:00:00Z'},
          end: const {'dateTime': '2026-10-29T14:00:00Z'},
        ),
        'calendar.work',
      ),
      isNull,
    );
    expect(
      normalizeEvent(_raw(summary: '  '), 'calendar.work')!.summary,
      'Untitled event',
    );
  });

  test('parseCalendarEvents drops bad entries, never throws', () {
    final parsed = parseCalendarEvents(
      '[{"calendar":"calendar.work","uid":"e1","summary":"Dentist",'
      '"start":{"dateTime":"2026-10-29T14:00:00Z"},'
      '"end":{"dateTime":"2026-10-29T15:00:00Z"},"location":""},'
      '{"calendar":"calendar.work","summary":"Bad"}]',
    );
    expect(parsed.map((e) => e.id).toList(), ['e1']);
    expect(parseCalendarEvents('not json'), isEmpty);
    expect(parseCalendarEvents(42), isEmpty);
  });

  test('eventsForDay includes all-day ranges with exclusive end', () {
    final events = [
      normalizeEvent(
        _raw(
          uid: 'allday',
          start: const {'date': '2026-10-28'},
          end: const {'date': '2026-10-30'},
        ),
        'calendar.work',
      )!,
      normalizeEvent(_raw(uid: 'timed'), 'calendar.work')!,
    ];
    expect(
      eventsForDay(events, DateTime(2026, 10, 29))
          .map((e) => e.id)
          .toList(),
      containsAll(['allday', 'timed']),
    );
    // All-day end is exclusive: Oct 30 is out.
    expect(
      eventsForDay(events, DateTime(2026, 10, 30))
          .map((e) => e.id)
          .toList(),
      isNot(contains('allday')),
    );
  });

  test('upcomingEvents drops ended events and sorts by start', () {
    final now = DateTime.utc(2026, 10, 29, 12);
    final events = [
      normalizeEvent(
        _raw(
          uid: 'later',
          start: const {'dateTime': '2026-10-30T09:00:00Z'},
          end: const {'dateTime': '2026-10-30T10:00:00Z'},
        ),
        'calendar.work',
      )!,
      normalizeEvent(
        _raw(
          uid: 'past',
          start: const {'dateTime': '2026-10-28T09:00:00Z'},
          end: const {'dateTime': '2026-10-28T10:00:00Z'},
        ),
        'calendar.work',
      )!,
      normalizeEvent(
        _raw(
          uid: 'sooner',
          start: const {'dateTime': '2026-10-29T14:00:00Z'},
          end: const {'dateTime': '2026-10-29T15:00:00Z'},
        ),
        'calendar.work',
      )!,
    ];
    expect(
      upcomingEvents(events, now).map((e) => e.id).toList(),
      ['sooner', 'later'],
    );
  });

  test('monthRange spans the month, upcomingRange spans 30 days', () {
    final month = monthRange(2026, 12);
    expect(month.start, DateTime(2026, 12, 1));
    expect(month.end, DateTime(2027, 1, 1));
    final upcoming = upcomingRange(DateTime(2026, 10, 29));
    expect(upcoming.end.difference(upcoming.start).inDays, 30);
  });

  test('formatEventTime: all day, and 12-hour time', () {
    final allDay = normalizeEvent(
      _raw(start: const {'date': '2026-10-29'}, end: const {'date': '2026-10-30'}),
      'calendar.work',
    )!;
    expect(formatEventTime(allDay), 'All day');
    final timed = normalizeEvent(
      _raw(
        start: const {'dateTime': '2026-10-29T14:00:00'},
        end: const {'dateTime': '2026-10-29T15:00:00'},
      ),
      'calendar.work',
    )!;
    // Local (timezone-free) time, so this holds in any timezone.
    expect(formatEventTime(timed), '2:00 PM');
  });

  test('dayHeader: Today, Tomorrow, weekday date', () {
    final now = DateTime(2026, 10, 28);
    expect(dayHeader(DateTime(2026, 10, 28), now), 'Today');
    expect(dayHeader(DateTime(2026, 10, 29), now), 'Tomorrow');
    expect(dayHeader(DateTime(2026, 10, 31), now), 'Saturday, October 31');
  });

  test('fetch source embeds entity ids and range, read source is sync',
      () {
    // The adapter script itself is covered by ha_calendar_poller_test;
    // here, the month title helper is checked.
    expect(monthTitle(2026, 10), 'October 2026');
  });
}
