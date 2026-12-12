// Pure clock formatting, so the faces' time/date strings are
// unit-testable without widgets.

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _months = [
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

String _two(int value) => value.toString().padLeft(2, '0');

/// "14:05" — 24-hour time, as the old Clock 2 face showed it
/// (hourCycle h23).
String formatTime(DateTime now) => '${_two(now.hour)}:${_two(now.minute)}';

/// "2:05" — 12-hour time without a leading zero, as the old Clock 1
/// and Weather faces showed it (Intl hour "numeric").
String formatTime12h(DateTime now) {
  final hour = now.hour % 12 == 0 ? 12 : now.hour % 12;
  return '$hour:${_two(now.minute)}';
}

/// "AM" / "PM", the period shown beside the old Clock 1 time.
String formatPeriod(DateTime now) => now.hour < 12 ? 'AM' : 'PM';

/// "Oct 28, 2026" — month short, day, year, as the old Clock 2
/// date line showed it (uppercased by the face's text style).
String formatMonthDayYear(DateTime now) =>
    '${_months[now.month - 1].substring(0, 3)} ${now.day}, ${now.year}';

String formatTimeWithSeconds(DateTime now) =>
    '${formatTime(now)}:${_two(now.second)}';

/// "Wednesday, October 28" — no year, matching the old clock faces.
String formatDate(DateTime now) =>
    '${_weekdays[now.weekday - 1]}, ${_months[now.month - 1]} ${now.day}';

/// Hue for the Flow face: a full spectrum sweep midnight to midnight.
double flowHueFor(DateTime now) =>
    ((now.hour * 60 + now.minute) / 1440) * 360;

/// "07" — the Flow face's stacked hour, zero-padded like its
/// minutes so the pair always reads two digits over two.
String flowHourText(DateTime now) =>
    _two(now.hour % 12 == 0 ? 12 : now.hour % 12);

/// "11 AM" — 12-hour hour label, as the old Weather face showed
/// hourly forecast labels (Intl hour "numeric").
String formatHour12h(DateTime now) {
  final hour = now.hour % 12 == 0 ? 12 : now.hour % 12;
  return '$hour ${now.hour < 12 ? 'AM' : 'PM'}';
}
