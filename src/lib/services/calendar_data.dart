import 'dart:convert';
import 'app_log.dart';

/// Calendar normalization, mirroring the old desktop calendar-data
/// model (calendar entities, events with start/end/summary, upcoming
/// sorting). Pure functions, unit-testable. No events are synthesized.

const int maxCalendars = 20;
const int maxEvents = 240;

class CalendarEntity {
  const CalendarEntity({required this.entityId, required this.name});

  final String entityId;
  final String name;
}

CalendarEntity? normalizeCalendar(Map<String, dynamic> entity) {
  final entityId = entity['entity_id'];
  if (entityId is! String ||
      !RegExp(r'^calendar\.[a-z0-9_]+$').hasMatch(entityId)) {
    return null;
  }
  final attributes = entity['attributes'];
  final attrs = attributes is Map<String, dynamic> ? attributes : {};
  final friendlyName = attrs['friendly_name'];
  // The calendars API list uses a top-level name, not attributes.
  final apiName = entity['name'];
  final name = friendlyName is String && friendlyName.trim().isNotEmpty
      ? friendlyName.trim()
      : apiName is String && apiName.trim().isNotEmpty
          ? apiName.trim()
          : entityId;
  return CalendarEntity(entityId: entityId, name: name);
}

List<CalendarEntity> parseCalendarEntities(dynamic value) {
  if (value is! String) return [];
  try {
    final decoded = jsonDecode(value);
    if (decoded is! List) return [];
    return decoded
      .whereType<Map<String, dynamic>>()
      .map(normalizeCalendar)
      .whereType<CalendarEntity>()
      .take(maxCalendars)
      .toList();
  } catch (e) {
    AppLog.warn('calendar', 'calendar entities parse failed', e);
    return [];
  }
}

class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.calendarEntity,
    required this.summary,
    required this.start,
    required this.end,
    required this.allDay,
    required this.location,
    this.description = '',
  });

  final String id;
  final String calendarEntity;
  final String summary;

  /// Timed: the event instant. All-day: UTC midnight of the date.
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String location;

  /// HA event description/notes, when HA provides one.
  /// Displayed in the Calendar app detail view, and sent
  /// back on create/update so an edit does not drop it.
  final String description;

  /// Date key (YYYY-MM-DD) for all-day events, in UTC; for timed
  /// events this is the local date of the start instant.
  String get startDateKey {
    if (allDay) {
      return '${start.year.toString().padLeft(4, '0')}-'
          '${start.month.toString().padLeft(2, '0')}-'
          '${start.day.toString().padLeft(2, '0')}';
    }
    final local = start.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}

class _ParsedDate {
  _ParsedDate({required this.allDay, required this.instant, required this.key});

  final bool allDay;
  final DateTime instant;
  final String key;
}

_ParsedDate? _parseDateValue(dynamic value) {
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return null;
    return _ParsedDate(allDay: false, instant: parsed, key: '');
  }
  if (value is! Map<String, dynamic>) return null;
  final date = value['date'];
  if (date is String &&
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
    final parts = date.split('-').map(int.parse).toList();
    return _ParsedDate(
      allDay: true,
      instant: DateTime.utc(parts[0], parts[1], parts[2]),
      key: date,
    );
  }
  final dateTime = value['dateTime'];
  if (dateTime is String) {
    final parsed = DateTime.tryParse(dateTime);
    if (parsed == null) return null;
    return _ParsedDate(allDay: false, instant: parsed, key: '');
  }
  return null;
}

CalendarEvent? normalizeEvent(Map<String, dynamic> raw, String entityId) {
  final start = _parseDateValue(raw['start']);
  final end = _parseDateValue(raw['end']);
  if (start == null || end == null) return null;
  if (start.allDay != end.allDay) return null;
  if (end.instant.isBefore(start.instant)) return null;
  final summaryRaw = raw['summary'];
  final summary = summaryRaw is String && summaryRaw.trim().isNotEmpty
      ? summaryRaw.trim()
      : 'Untitled event';
  final uid = raw['uid'];
  final startKey = start.allDay ? start.key : start.instant.toIso8601String();
  final id = uid is String && uid.isNotEmpty
      ? uid
      : '$entityId:$startKey:$summary';
  final locationRaw = raw['location'];
  final descriptionRaw = raw['description'];
  return CalendarEvent(
    id: id.length > 180 ? id.substring(0, 180) : id,
    calendarEntity: entityId,
    summary: summary.length > 240 ? summary.substring(0, 240) : summary,
    start: start.instant,
    end: end.instant,
    allDay: start.allDay,
    location: locationRaw is String ? locationRaw : '',
    description: descriptionRaw is String ? descriptionRaw : '',
  );
}

/// Parses the adapter's flattened event JSON: a list of
/// {calendar, uid, summary, start, end, location} maps.
List<CalendarEvent> parseCalendarEvents(dynamic value) {
  if (value is! String) return [];
  try {
    final decoded = jsonDecode(value);
    if (decoded is! List) return [];
    final events = <CalendarEvent>[];
    for (final raw in decoded) {
      if (raw is! Map<String, dynamic>) continue;
      final calendar = raw['calendar'];
      if (calendar is! String) continue;
      final event = normalizeEvent(raw, calendar);
      if (event != null) events.add(event);
      if (events.length >= maxEvents) break;
    }
    return events;
  } catch (e) {
    AppLog.warn('calendar', 'calendar events parse failed', e);
    return [];
  }
}

int _compareEvents(CalendarEvent a, CalendarEvent b) {
  final byStart = a.start.compareTo(b.start);
  if (byStart != 0) return byStart;
  return a.summary.compareTo(b.summary);
}

/// A user-initiated calendar change, sent to HA via the
/// calendar adapter's control channel (bridge callService, like
/// TodoControl). Service is one of create_event, update_event,
/// delete_event. For update/delete, [uid] is the HA event uid
/// (CalendarEvent.id when HA supplied one); for create it is
/// null. [event] carries the fields to write, for create and
/// update; for delete it is null.
class CalendarControl {
  const CalendarControl({
    required this.service,
    required this.entityId,
    this.uid,
    this.event,
  });

  final String service;
  final String entityId;
  final String? uid;
  final CalendarEvent? event;
}

/// Fields for a new or edited event, as entered in the
/// Calendar app form. Start/end are local dates/times for
/// timed events, UTC midnights for all-day events (same
/// convention as CalendarEvent).
class CalendarEventDraft {
  const CalendarEventDraft({
    required this.summary,
    required this.start,
    required this.end,
    required this.allDay,
    required this.location,
    required this.description,
  });

  final String summary;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String location;
  final String description;

  CalendarEventDraft copyWith({
    String? summary,
    DateTime? start,
    DateTime? end,
    bool? allDay,
    String? location,
    String? description,
  }) {
    return CalendarEventDraft(
      summary: summary ?? this.summary,
      start: start ?? this.start,
      end: end ?? this.end,
      allDay: allDay ?? this.allDay,
      location: location ?? this.location,
      description: description ?? this.description,
    );
  }
}

CalendarEventDraft draftFromEvent(CalendarEvent event) {
  return CalendarEventDraft(
    summary: event.summary,
    start: event.start,
    end: event.end,
    allDay: event.allDay,
    location: event.location,
    description: event.description,
  );
}

/// Events sorted by start, then summary. Duplicate ids are dropped
/// (the same event can arrive from overlapping fetches).
List<CalendarEvent> sortEvents(List<CalendarEvent> events) {
  final seen = <String>{};
  final deduped =
      events.where((event) => seen.add(event.id)).toList();
  deduped.sort(_compareEvents);
  return deduped.take(maxEvents).toList();
}

/// Events overlapping a calendar day (local date). All-day events
/// use their date range with an exclusive end; timed events overlap
/// if they intersect the day.
List<CalendarEvent> eventsForDay(List<CalendarEvent> events, DateTime day) {
  final dayStart = DateTime(day.year, day.month, day.day);
  final dayEnd = dayStart.add(const Duration(days: 1));
  final dayKey =
      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
  return sortEvents(events.where((event) {
    if (event.allDay) {
      final startKey = event.startDateKey;
      final endKey =
          '${event.end.year.toString().padLeft(4, '0')}-${event.end.month.toString().padLeft(2, '0')}-${event.end.day.toString().padLeft(2, '0')}';
      return startKey.compareTo(dayKey) <= 0 && dayKey.compareTo(endKey) < 0;
    }
    final startLocal = event.start.toLocal();
    final endLocal = event.end.toLocal();
    return startLocal.isBefore(dayEnd) && endLocal.isAfter(dayStart);
  }).toList());
}

/// Upcoming events: ending after now, sorted chronologically.
List<CalendarEvent> upcomingEvents(List<CalendarEvent> events, DateTime now) {
  return sortEvents(
    events.where((event) => event.end.isAfter(now)).toList(),
  );
}

/// First day of the month, and first day of the next month, as
/// local dates (for the Calendar face range).
({DateTime start, DateTime end}) monthRange(int year, int month) {
  final start = DateTime(year, month, 1);
  final end = month == 12
      ? DateTime(year + 1, 1, 1)
      : DateTime(year, month + 1, 1);
  return (start: start, end: end);
}

/// Upcoming range: now to now + 30 days, mirroring the old runtime.
({DateTime start, DateTime end}) upcomingRange(DateTime now) {
  return (start: now, end: now.add(const Duration(days: 30)));
}

String formatEventTime(CalendarEvent event) {
  if (event.allDay) return 'All day';
  final local = event.start.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $suffix';
}

const _weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String monthTitle(int year, int month) => '${_monthNames[month - 1]} $year';

String dayHeader(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(day.year, day.month, day.day);
  final diff = target.difference(today).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  return '${_weekdayNames[day.weekday - 1]}, ${_monthNames[day.month - 1]} ${day.day}';
}

/// Calendar app only (Roadmap 2, HomeView photo): the full
/// date, always — no Today/Tomorrow relative label, unlike
/// dayHeader, which the face and Upcoming views keep.
String fullDayHeader(DateTime day) =>
    '${_weekdayNames[day.weekday - 1]}, ${_monthNames[day.month - 1]} ${day.day}';

/// Sunday-first grid: how many other-month days lead the month
/// (FullCalendar's Sunday-first grid, as on desktop).
int sundayFirstLeading(int year, int month) {
  final first = DateTime(year, month, 1);
  return first.weekday % 7;
}

/// First cell of the Sunday-first 6-week grid for a month.
/// Calendar arithmetic, not a Duration: subtracting 24-hour
/// steps across a fall-back DST transition lands at 23:00 the
/// previous day and can shift the start by a day.
DateTime sundayFirstGridStart(int year, int month) {
  final first = DateTime(year, month, 1);
  return DateTime(
    first.year,
    first.month,
    first.day - sundayFirstLeading(year, month),
  );
}

/// A grid cell's date: [gridStart] plus [index] calendar days.
/// Do NOT use gridStart.add(Duration(days: index)): across a
/// fall-back DST transition (Nov 1 2026 in the US, a 25-hour
/// day) a 24-hour step lands at 23:00 the previous day, so the
/// October 2026 grid's last row read 1, 1, 2, 3, 4, 5, 6 —
/// November 1 duplicated, November 7 missing. The DateTime
/// constructor normalises calendar fields, so it cannot
/// duplicate or skip a date at any DST transition.
DateTime gridDate(DateTime gridStart, int index) {
  return DateTime(
    gridStart.year,
    gridStart.month,
    gridStart.day + index,
  );
}

String _time12h(DateTime local) {
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour < 12 ? 'AM' : 'PM';
  return '$hour:$minute $suffix';
}

/// "9:00 AM - 10:00 AM" for timed events, "All day" for all-day
/// events — the time range shown on desktop Upcoming rows, with
/// a clock icon in the face.
String formatEventTimeRange(CalendarEvent event) {
  if (event.allDay) return 'All day';
  return '${_time12h(event.start.toLocal())} - ${_time12h(event.end.toLocal())}';
}

const _shortMonthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _time12hNoSuffix(DateTime local) {
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

/// Calendar app only (Roadmap 2, HomeView photo): the timed
/// event's second line — "Apr 17, 3:00–4:00 PM", date first,
/// then the range with a single suffix, as in the photo.
/// If the range crosses AM/PM, both suffixes are shown, since
/// a single suffix would then be ambiguous.
String formatEventDateTimeRange(CalendarEvent event) {
  final start = event.start.toLocal();
  final end = event.end.toLocal();
  final date =
      '${_shortMonthNames[start.month - 1]} ${start.day}';
  final startSuffix = start.hour < 12 ? 'AM' : 'PM';
  final endSuffix = end.hour < 12 ? 'AM' : 'PM';
  final range = startSuffix == endSuffix
      ? '${_time12hNoSuffix(start)}–${_time12hNoSuffix(end)} $endSuffix'
      : '${_time12h(start)} – ${_time12h(end)}';
  return '$date, $range';
}
